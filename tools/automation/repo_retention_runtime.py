from __future__ import annotations

import argparse
import hashlib
import json
import os
import pathlib
import stat
import shutil
import subprocess
import time
from datetime import datetime, timezone
from typing import Iterable


DOC_CATEGORY_DIRS = {
    "active_requirements": pathlib.Path("project_docs") / "现役需求",
    "change_records": pathlib.Path("project_docs") / "变更记录",
    "regression_records": pathlib.Path("project_docs") / "回归测试",
}

TIMESTAMPED_LOG_GROUPS = {
    "godot_timestamped_logs": pathlib.Path("logs"),
}

TRASH_ROOT = pathlib.Path("trash")
RETENTION_LOG = TRASH_ROOT / "retention_actions.jsonl"
COPY_BUFFER_SIZE = 1024 * 1024


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def enforce_repo_retention(
    project_root: pathlib.Path,
    document_max_count: int = 10,
    runtime_max_count: int = 10,
    protect_paths: Iterable[pathlib.Path] | None = None,
    include_documents: bool = True,
    include_runtime: bool = True,
) -> list[dict]:
    project_root = project_root.resolve()
    protected = {path.resolve() for path in (protect_paths or []) if path.exists()}
    actions: list[dict] = []

    if include_documents:
        actions.extend(
            _retain_document_categories(
                project_root,
                max(document_max_count, 1),
                protected,
            )
        )

    if include_runtime:
        runtime_limit = max(runtime_max_count, 1)
        actions.extend(_retain_headless_runs(project_root, runtime_limit, protected))
        actions.extend(_retain_timestamped_logs(project_root, runtime_limit, protected))

    if actions:
        _append_retention_log(project_root, actions)
    return actions


def _retain_document_categories(
    project_root: pathlib.Path,
    max_count: int,
    protected: set[pathlib.Path],
) -> list[dict]:
    actions: list[dict] = []
    for category_name, relative_dir in DOC_CATEGORY_DIRS.items():
        category_dir = project_root / relative_dir
        if not category_dir.exists():
            continue
        entries = [path for path in category_dir.iterdir() if path.is_file()]
        actions.extend(
            _recycle_overflow_entries(
                entries=entries,
                max_count=max_count,
                protected=protected,
                category_name=category_name,
                trash_base=project_root / TRASH_ROOT / relative_dir,
            )
        )
    return actions


def _retain_headless_runs(
    project_root: pathlib.Path,
    max_count: int,
    protected: set[pathlib.Path],
) -> list[dict]:
    headless_root = project_root / "logs" / "headless_runs"
    if not headless_root.exists():
        return []

    grouped_entries: dict[str, list[pathlib.Path]] = {}
    for entry in headless_root.iterdir():
        if not entry.is_dir():
            continue
        run_label = _read_headless_label(entry)
        grouped_entries.setdefault(run_label, []).append(entry)

    actions: list[dict] = []
    for run_label, entries in grouped_entries.items():
        actions.extend(
            _recycle_overflow_entries(
                entries=entries,
                max_count=max_count,
                protected=protected,
                category_name=f"headless_runs:{run_label}",
                trash_base=project_root / TRASH_ROOT / "logs" / "headless_runs" / run_label,
            )
        )
    return actions


def _retain_timestamped_logs(
    project_root: pathlib.Path,
    max_count: int,
    protected: set[pathlib.Path],
) -> list[dict]:
    logs_dir = project_root / TIMESTAMPED_LOG_GROUPS["godot_timestamped_logs"]
    if not logs_dir.exists():
        return []

    entries = sorted(logs_dir.glob("godot20*.log"))
    return _recycle_overflow_entries(
        entries=entries,
        max_count=max_count,
        protected=protected,
        category_name="godot_timestamped_logs",
        trash_base=project_root / TRASH_ROOT / "logs" / "godot_timestamped_logs",
    )


def _recycle_overflow_entries(
    entries: list[pathlib.Path],
    max_count: int,
    protected: set[pathlib.Path],
    category_name: str,
    trash_base: pathlib.Path,
) -> list[dict]:
    if len(entries) <= max_count:
        return []

    sorted_entries = sorted(
        entries,
        key=lambda path: (_safe_mtime(path), path.name.lower()),
        reverse=True,
    )
    candidate_entries = [
        entry
        for entry in reversed(sorted_entries)
        if entry.resolve() not in protected
    ]
    active_unprotected_count = len(candidate_entries)

    actions: list[dict] = []
    for entry in candidate_entries:
        if active_unprotected_count <= max_count:
            break

        destination, copy_reused = _resolve_destination_path(entry, trash_base)
        destination.parent.mkdir(parents=True, exist_ok=True)
        action = _recycle_entry(
            entry=entry,
            destination=destination,
            category_name=category_name,
            retention_limit=max_count,
            copy_reused=copy_reused,
        )
        actions.append(action)
        if action.get("status") in {"copied_verified_deleted_source", "source_missing"}:
            active_unprotected_count -= 1
    return actions


def _recycle_entry(
    entry: pathlib.Path,
    destination: pathlib.Path,
    category_name: str,
    retention_limit: int,
    copy_reused: bool = False,
) -> dict:
    source = entry.resolve()
    action = {
        "timestamp_utc": now_iso(),
        "category": category_name,
        "reason": "retention_overflow",
        "retention_limit": retention_limit,
        "source": str(source),
        "destination": str(destination.resolve()),
        "strategy": "copy_verify_delete",
    }

    if not entry.exists():
        action["status"] = "source_missing"
        return action

    action["copy_reused"] = copy_reused
    if copy_reused:
        action["copy_ok"] = True
    else:
        copy_result = _copy_entry(entry, destination)
        action["copy_ok"] = copy_result["ok"]
        if not copy_result["ok"]:
            action["status"] = "copy_failed"
            action["copy_error"] = copy_result.get("error", "")
            return action

    verify_result = _verify_copy(entry, destination)
    action["verify_ok"] = verify_result["ok"]
    if not verify_result["ok"]:
        action["status"] = "verify_failed"
        action["verify_error"] = verify_result.get("error", "")
        return action

    delete_result = _delete_source(entry)
    action["delete_ok"] = delete_result["ok"]
    if delete_result["ok"]:
        action["status"] = "copied_verified_deleted_source"
        return action

    action["status"] = "delete_failed_source_retained"
    action["delete_error"] = delete_result.get("error", "")
    return action


def _copy_entry(source: pathlib.Path, destination: pathlib.Path) -> dict:
    try:
        if source.is_dir():
            shutil.copytree(source, destination)
        else:
            shutil.copy2(source, destination)
        return {"ok": True}
    except OSError as exc:
        return {"ok": False, "error": str(exc)}


def _verify_copy(source: pathlib.Path, destination: pathlib.Path) -> dict:
    try:
        if source.is_dir():
            source_manifest = _build_directory_manifest(source)
            destination_manifest = _build_directory_manifest(destination)
            if source_manifest != destination_manifest:
                return {"ok": False, "error": "directory_manifest_mismatch"}
            return {"ok": True}

        if not destination.exists():
            return {"ok": False, "error": "destination_missing"}
        if source.stat().st_size != destination.stat().st_size:
            return {"ok": False, "error": "file_size_mismatch"}
        if _hash_file(source) != _hash_file(destination):
            return {"ok": False, "error": "file_hash_mismatch"}
        return {"ok": True}
    except OSError as exc:
        return {"ok": False, "error": str(exc)}


def _delete_source(source: pathlib.Path) -> dict:
    last_error: OSError | None = None
    for attempt in range(6):
        try:
            if source.is_dir():
                _prepare_tree_for_delete(source)
                shutil.rmtree(source, onerror=_handle_remove_readonly)
            else:
                _unlink_with_retry(source)
            return {"ok": True, "attempts": attempt + 1}
        except OSError as exc:
            last_error = exc
            time.sleep(0.25 * (attempt + 1))
    powershell_result = _delete_source_with_powershell(source)
    if powershell_result["ok"]:
        powershell_result["attempts"] = powershell_result.get("attempts", 1) + 6
        return powershell_result

    combined_errors: list[str] = []
    if last_error is not None:
        combined_errors.append(str(last_error))
    fallback_error = powershell_result.get("error", "")
    if fallback_error:
        combined_errors.append(f"powershell_fallback: {fallback_error}")
    return {"ok": False, "error": " | ".join(combined_errors)}


def _build_directory_manifest(root: pathlib.Path) -> dict:
    files: list[dict] = []
    directories: list[str] = []
    total_bytes = 0

    for path in sorted(root.rglob("*")):
        relative_path = path.relative_to(root).as_posix()
        if path.is_dir():
            directories.append(relative_path)
            continue
        file_size = path.stat().st_size
        total_bytes += file_size
        files.append(
            {
                "relative_path": relative_path,
                "size": file_size,
                "sha256": _hash_file(path),
            }
        )

    return {
        "directories": directories,
        "files": files,
        "file_count": len(files),
        "total_bytes": total_bytes,
    }


def _hash_file(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source_file:
        while True:
            chunk = source_file.read(COPY_BUFFER_SIZE)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def _build_destination_path(source: pathlib.Path, trash_base: pathlib.Path) -> pathlib.Path:
    candidate = trash_base / source.name
    if not candidate.exists():
        return candidate

    stem = candidate.stem
    suffix = candidate.suffix
    index = 1
    while True:
        numbered = candidate.with_name(f"{stem}_{index}{suffix}")
        if not numbered.exists():
            return numbered
        index += 1


def _resolve_destination_path(source: pathlib.Path, trash_base: pathlib.Path) -> tuple[pathlib.Path, bool]:
    existing_destination = _find_existing_verified_destination(source, trash_base)
    if existing_destination is not None:
        return existing_destination, True
    return _build_destination_path(source, trash_base), False


def _find_existing_verified_destination(
    source: pathlib.Path,
    trash_base: pathlib.Path,
) -> pathlib.Path | None:
    if not trash_base.exists():
        return None

    for candidate in _iter_destination_candidates(source, trash_base):
        if not candidate.exists():
            continue
        verify_result = _verify_copy(source, candidate)
        if verify_result["ok"]:
            return candidate
    return None


def _iter_destination_candidates(source: pathlib.Path, trash_base: pathlib.Path) -> list[pathlib.Path]:
    candidates: list[pathlib.Path] = []
    direct_candidate = trash_base / source.name
    if direct_candidate.exists():
        candidates.append(direct_candidate)

    if not trash_base.exists():
        return candidates

    if source.suffix:
        numbered_prefix = f"{source.stem}_"
        expected_suffix = source.suffix
    else:
        numbered_prefix = f"{source.name}_"
        expected_suffix = ""

    for entry in sorted(trash_base.iterdir(), key=lambda path: path.name.lower()):
        if entry == direct_candidate:
            continue
        if source.suffix:
            if not entry.name.startswith(numbered_prefix) or entry.suffix != expected_suffix:
                continue
        else:
            if not entry.name.startswith(numbered_prefix):
                continue
        candidates.append(entry)
    return candidates


def _append_retention_log(project_root: pathlib.Path, actions: list[dict]) -> None:
    log_path = project_root / RETENTION_LOG
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open("a", encoding="utf-8") as log_file:
        for action in actions:
            log_file.write(json.dumps(action, ensure_ascii=False) + "\n")


def _read_headless_label(run_dir: pathlib.Path) -> str:
    meta_path = run_dir / "meta.json"
    if meta_path.exists():
        try:
            payload = json.loads(meta_path.read_text(encoding="utf-8"))
            label = str(payload.get("label", "")).strip()
            if label:
                return label
        except (OSError, json.JSONDecodeError):
            pass

    parts = run_dir.name.split("_", 1)
    if len(parts) == 2 and parts[1]:
        return parts[1]
    return run_dir.name


def _safe_mtime(path: pathlib.Path) -> float:
    try:
        return path.stat().st_mtime
    except OSError:
        return 0.0


def _unlink_with_retry(path: pathlib.Path) -> None:
    try:
        path.unlink()
        return
    except PermissionError:
        path.chmod(stat.S_IWRITE)
        path.unlink()


def _delete_source_with_powershell(source: pathlib.Path) -> dict:
    if os.name != "nt":
        return {"ok": False, "error": "powershell_fallback_unsupported"}

    target_literal = str(source).replace("'", "''")
    command = (
        "$ErrorActionPreference = 'Stop'; "
        "$target = '%s'; "
        "if (Test-Path -LiteralPath $target) { "
        "Remove-Item -LiteralPath $target -Force%s -ErrorAction Stop "
        "}"
    ) % (target_literal, " -Recurse" if source.is_dir() else "")

    try:
        completed = subprocess.run(
            [
                "powershell",
                "-NoProfile",
                "-NonInteractive",
                "-ExecutionPolicy",
                "Bypass",
                "-Command",
                command,
            ],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
    except OSError as exc:
        return {"ok": False, "error": str(exc)}

    if completed.returncode == 0 and not source.exists():
        return {"ok": True, "fallback": "powershell"}

    output = "\n".join(part for part in [completed.stdout.strip(), completed.stderr.strip()] if part)
    return {
        "ok": False,
        "error": output or f"powershell_exit_{completed.returncode}",
    }


def _prepare_tree_for_delete(root: pathlib.Path) -> None:
    if not root.exists():
        return
    for path in sorted(root.rglob("*"), reverse=True):
        try:
            path.chmod(stat.S_IWRITE)
        except OSError:
            continue
    try:
        root.chmod(stat.S_IWRITE)
    except OSError:
        pass


def _handle_remove_readonly(func, path: str, exc_info) -> None:
    _ = exc_info
    target = pathlib.Path(path)
    target.chmod(stat.S_IWRITE)
    func(path)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Enforce bounded retention for docs and runtime logs.")
    parser.add_argument("--project-root", default=".")
    parser.add_argument("--max-count", type=int, default=None)
    parser.add_argument("--document-max-count", type=int, default=10)
    parser.add_argument("--runtime-max-count", type=int, default=10)
    parser.add_argument("--documents-only", action="store_true")
    parser.add_argument("--runtime-only", action="store_true")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    if args.documents_only and args.runtime_only:
        raise SystemExit("--documents-only and --runtime-only cannot be used together.")

    document_max_count = max(args.document_max_count, 1)
    runtime_max_count = max(args.runtime_max_count, 1)
    if args.max_count is not None:
        legacy_max_count = max(args.max_count, 1)
        document_max_count = legacy_max_count
        runtime_max_count = legacy_max_count

    include_documents = not args.runtime_only
    include_runtime = not args.documents_only

    actions = enforce_repo_retention(
        project_root=pathlib.Path(args.project_root),
        document_max_count=document_max_count,
        runtime_max_count=runtime_max_count,
        include_documents=include_documents,
        include_runtime=include_runtime,
    )
    failure_statuses = {
        "copy_failed",
        "verify_failed",
        "delete_failed_source_retained",
    }
    failure_count = sum(1 for action in actions if action.get("status") in failure_statuses)
    deleted_source_count = sum(
        1 for action in actions if action.get("status") == "copied_verified_deleted_source"
    )
    source_missing_count = sum(
        1 for action in actions if action.get("status") == "source_missing"
    )
    reused_copy_count = sum(1 for action in actions if bool(action.get("copy_reused", False)))
    summary_status = "warning" if failure_count > 0 else "ok"
    print(
        json.dumps(
            {
                "status": summary_status,
                "action_count": len(actions),
                "failure_count": failure_count,
                "deleted_source_count": deleted_source_count,
                "source_missing_count": source_missing_count,
                "reused_copy_count": reused_copy_count,
                "document_max_count": document_max_count,
                "runtime_max_count": runtime_max_count,
                "include_documents": include_documents,
                "include_runtime": include_runtime,
            },
            ensure_ascii=False,
        )
    )
    return 0 if failure_count == 0 else 2


if __name__ == "__main__":
    raise SystemExit(main())
