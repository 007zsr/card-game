from __future__ import annotations

import argparse
import collections
import json
import os
import pathlib
import signal
import subprocess
import sys
import threading
import time
from datetime import datetime, timezone
from typing import Any


EVENT_PREFIXES = {
    "HEADLESS_AGENT_HEARTBEAT\t": "heartbeat",
    "HEADLESS_AGENT_STAGE\t": "stage",
    "HEADLESS_AGENT_RESULT\t": "result",
}

CREATE_NEW_PROCESS_GROUP = getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0)
AUTOMATION_DIR = pathlib.Path(__file__).resolve().parents[1] / "automation"
if str(AUTOMATION_DIR) not in sys.path:
    sys.path.insert(0, str(AUTOMATION_DIR))

try:
    from repo_retention_runtime import enforce_repo_retention
except Exception:  # pragma: no cover - retention should never block runs
    enforce_repo_retention = None


class RunState:
    def __init__(self, tail_size: int) -> None:
        now = time.time()
        self.started_at = now
        self.last_output_at = now
        self.last_stdout_at: float | None = None
        self.last_stderr_at: float | None = None
        self.last_output_source = ""
        self.last_heartbeat_at: float | None = None
        self.last_stage_at: float | None = None
        self.last_heartbeat_file_mtime: float | None = None
        self.saw_explicit_heartbeat = False
        self.current_stage = ""
        self.result_event: dict[str, Any] | None = None
        self.termination_reason = ""
        self.termination_details: dict[str, Any] = {}
        self.stdout_tail: collections.deque[str] = collections.deque(maxlen=tail_size)
        self.stderr_tail: collections.deque[str] = collections.deque(maxlen=tail_size)
        self.lock = threading.Lock()


def now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def sanitize_label(label: str) -> str:
    cleaned = []
    for char in label.strip():
        if char.isalnum() or char in {"-", "_"}:
            cleaned.append(char)
        else:
            cleaned.append("_")
    normalized = "".join(cleaned).strip("_")
    return normalized or "headless_run"


def write_json(path: pathlib.Path, payload: dict[str, Any]) -> None:
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")


def parse_event_line(line: str) -> tuple[str, dict[str, Any]] | None:
    for prefix, event_type in EVENT_PREFIXES.items():
        if not line.startswith(prefix):
            continue
        raw_payload = line[len(prefix) :].strip()
        try:
            payload = json.loads(raw_payload) if raw_payload else {}
        except json.JSONDecodeError:
            payload = {"raw_payload": raw_payload}
        return event_type, payload
    return None


def update_state_from_event(
    state: RunState,
    event_type: str,
    payload: dict[str, Any],
    heartbeat_log_path: pathlib.Path,
    event_time: float,
) -> None:
    heartbeat_record = {
        "captured_at": now_iso(),
        "event_type": event_type,
        "payload": payload,
    }
    with heartbeat_log_path.open("a", encoding="utf-8") as heartbeat_log:
        heartbeat_log.write(json.dumps(heartbeat_record, ensure_ascii=False) + "\n")

    with state.lock:
        if event_type in {"heartbeat", "stage"}:
            state.last_heartbeat_at = event_time
            state.last_stage_at = event_time
            stage_name = str(payload.get("stage", ""))
            if stage_name:
                state.current_stage = stage_name
        if event_type == "heartbeat":
            state.saw_explicit_heartbeat = True
        if event_type == "result":
            state.result_event = payload


def stream_reader(
    stream,
    stream_name: str,
    state: RunState,
    log_path: pathlib.Path,
    heartbeat_log_path: pathlib.Path,
) -> None:
    with log_path.open("a", encoding="utf-8") as log_file:
        while True:
            line = stream.readline()
            if line == "":
                break
            event_time = time.time()
            log_file.write(line)
            log_file.flush()
            normalized = line.rstrip("\r\n")
            with state.lock:
                state.last_output_at = event_time
                state.last_output_source = stream_name
                if stream_name == "stdout":
                    state.last_stdout_at = event_time
                    state.stdout_tail.append(normalized)
                else:
                    state.last_stderr_at = event_time
                    state.stderr_tail.append(normalized)
            parsed_event = parse_event_line(normalized)
            if parsed_event is not None:
                event_type, payload = parsed_event
                update_state_from_event(state, event_type, payload, heartbeat_log_path, event_time)


def refresh_heartbeat_from_file(state: RunState, heartbeat_file: pathlib.Path) -> None:
    if not heartbeat_file.exists():
        return
    try:
        heartbeat_stat = heartbeat_file.stat()
    except OSError:
        return

    modified_at = heartbeat_stat.st_mtime
    with state.lock:
        if state.last_heartbeat_file_mtime is not None and modified_at <= state.last_heartbeat_file_mtime:
            return
        state.last_heartbeat_file_mtime = modified_at
        state.last_heartbeat_at = modified_at

    try:
        payload = json.loads(heartbeat_file.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return

    with state.lock:
        stage_name = str(payload.get("stage", ""))
        if stage_name:
            state.current_stage = stage_name
        state.last_stage_at = modified_at
        if str(payload.get("event_type", "")) == "heartbeat":
            state.saw_explicit_heartbeat = True


def wait_for_exit(process: subprocess.Popen[str], timeout_sec: float) -> bool:
    deadline = time.time() + max(timeout_sec, 0.0)
    while time.time() < deadline:
        if process.poll() is not None:
            return True
        time.sleep(0.1)
    return process.poll() is not None


def terminate_process_tree(process: subprocess.Popen[str], grace_period_sec: float) -> dict[str, Any]:
    details: dict[str, Any] = {
        "graceful_attempted": False,
        "graceful_succeeded": False,
        "force_attempted": False,
        "force_succeeded": False,
        "tree_cleared": False,
    }
    if process.poll() is not None:
        details["tree_cleared"] = True
        return details

    details["graceful_attempted"] = True
    try:
        if os.name == "nt":
            process.send_signal(signal.CTRL_BREAK_EVENT)
        else:
            process.terminate()
    except Exception as exc:
        details["graceful_error"] = str(exc)

    details["graceful_succeeded"] = wait_for_exit(process, grace_period_sec)
    if details["graceful_succeeded"]:
        details["tree_cleared"] = True
        return details

    details["force_attempted"] = True
    if os.name == "nt":
        taskkill = subprocess.run(
            ["taskkill", "/PID", str(process.pid), "/T", "/F"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        details["taskkill_returncode"] = taskkill.returncode
        if taskkill.stdout.strip():
            details["taskkill_stdout"] = taskkill.stdout.strip()
        if taskkill.stderr.strip():
            details["taskkill_stderr"] = taskkill.stderr.strip()
    else:
        try:
            process.kill()
        except Exception as exc:
            details["force_error"] = str(exc)

    details["force_succeeded"] = wait_for_exit(process, max(1.0, min(grace_period_sec, 3.0)))
    details["tree_cleared"] = process.poll() is not None
    return details


def build_result_payload(
    args: argparse.Namespace,
    command: list[str],
    run_id: str,
    run_dir: pathlib.Path,
    heartbeat_file: pathlib.Path,
    process: subprocess.Popen[str] | None,
    state: RunState,
) -> dict[str, Any]:
    ended_at = time.time()
    refresh_heartbeat_from_file(state, heartbeat_file)
    with state.lock:
        result_event = dict(state.result_event or {})
        if state.termination_reason:
            final_status = state.termination_reason
        elif process is None:
            final_status = "launcher_error"
        elif process.returncode == 0:
            final_status = str(result_event.get("status", "success")) or "success"
        else:
            final_status = str(result_event.get("status", "script_error")) or "script_error"

        return {
            "run_id": run_id,
            "label": args.label,
            "status": final_status,
            "start_time_utc": datetime.fromtimestamp(state.started_at, timezone.utc).isoformat(),
            "end_time_utc": datetime.fromtimestamp(ended_at, timezone.utc).isoformat(),
            "duration_sec": round(ended_at - state.started_at, 3),
            "command": command,
            "project_path": str(pathlib.Path(args.project_path).resolve()),
            "script_path": args.script,
            "script_args": args.script_arg,
            "godot_path": str(pathlib.Path(args.godot).resolve()),
            "run_dir": str(run_dir.resolve()),
            "heartbeat_file": str(heartbeat_file.resolve()),
            "exit_code": None if process is None else process.returncode,
            "pid": None if process is None else process.pid,
            "last_output_source": state.last_output_source,
            "last_output_time_utc": None if state.last_output_at is None else datetime.fromtimestamp(state.last_output_at, timezone.utc).isoformat(),
            "last_stdout_time_utc": None if state.last_stdout_at is None else datetime.fromtimestamp(state.last_stdout_at, timezone.utc).isoformat(),
            "last_stderr_time_utc": None if state.last_stderr_at is None else datetime.fromtimestamp(state.last_stderr_at, timezone.utc).isoformat(),
            "last_heartbeat_time_utc": None if state.last_heartbeat_at is None else datetime.fromtimestamp(state.last_heartbeat_at, timezone.utc).isoformat(),
            "last_stage": state.current_stage,
            "termination_reason": state.termination_reason or "",
            "termination_details": state.termination_details,
            "script_reported_result": result_event,
            "stdout_tail": list(state.stdout_tail),
            "stderr_tail": list(state.stderr_tail),
        }


def monitor_process(
    args: argparse.Namespace,
    process: subprocess.Popen[str],
    state: RunState,
    heartbeat_file: pathlib.Path,
) -> None:
    while process.poll() is None:
        time.sleep(0.25)
        refresh_heartbeat_from_file(state, heartbeat_file)
        now = time.time()
        with state.lock:
            elapsed = now - state.started_at
            idle_age = now - state.last_output_at
            heartbeat_age = None if state.last_heartbeat_at is None else now - state.last_heartbeat_at
            saw_explicit_heartbeat = state.saw_explicit_heartbeat

        if args.total_timeout_sec > 0 and elapsed >= args.total_timeout_sec:
            state.termination_reason = "timeout_total"
            break

        heartbeat_recent = (
            heartbeat_age is not None
            and args.heartbeat_timeout_sec > 0
            and heartbeat_age < args.heartbeat_timeout_sec
        )
        if args.idle_timeout_sec > 0 and idle_age >= args.idle_timeout_sec and not heartbeat_recent:
            state.termination_reason = "timeout_idle"
            break

        if (
            args.heartbeat_timeout_sec > 0
            and saw_explicit_heartbeat
            and heartbeat_age is not None
            and heartbeat_age >= args.heartbeat_timeout_sec
            and idle_age < args.idle_timeout_sec
        ):
            state.termination_reason = "heartbeat_lost"
            break

    if state.termination_reason:
        state.termination_details = terminate_process_tree(process, args.grace_period_sec)
        if not state.termination_details.get("tree_cleared", False):
            state.termination_reason = "forced_kill"


def build_command(args: argparse.Namespace, heartbeat_file: pathlib.Path, run_id: str) -> list[str]:
    command = [
        str(pathlib.Path(args.godot).resolve()),
        "--headless",
        "--path",
        str(pathlib.Path(args.project_path).resolve()),
        "-s",
        args.script,
        "--",
        "--agent-run-id",
        run_id,
        "--heartbeat-file",
        str(heartbeat_file.resolve()),
        "--agent-label",
        args.label,
    ]
    command.extend(args.script_arg)
    return command


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Run Godot headless scripts through a monitored agent.")
    parser.add_argument("--godot", required=True)
    parser.add_argument("--project-path", required=True)
    parser.add_argument("--script", required=True)
    parser.add_argument("--script-arg", action="append", default=[])
    parser.add_argument("--label", default="headless_run")
    parser.add_argument("--logs-root", default="logs/headless_runs")
    parser.add_argument("--total-timeout-sec", type=float, default=60.0)
    parser.add_argument("--idle-timeout-sec", type=float, default=20.0)
    parser.add_argument("--heartbeat-timeout-sec", type=float, default=15.0)
    parser.add_argument("--grace-period-sec", type=float, default=3.0)
    parser.add_argument("--tail-lines", type=int, default=40)
    return parser.parse_args()


def run_retention_maintenance(project_root: pathlib.Path, protected_path: pathlib.Path) -> list[dict[str, Any]]:
    if enforce_repo_retention is None:
        return []
    try:
        return enforce_repo_retention(
            project_root=project_root,
            document_max_count=10,
            runtime_max_count=10,
            protect_paths=[protected_path],
        )
    except Exception as exc:  # pragma: no cover - keep run results even if retention maintenance fails
        return [
            {
                "category": "retention_error",
                "message": str(exc),
            }
        ]


def main() -> int:
    args = parse_args()
    label = sanitize_label(args.label)
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    run_id = f"{timestamp}_{label}"
    project_root = pathlib.Path(args.project_path).resolve()
    logs_root = pathlib.Path(args.logs_root)
    if not logs_root.is_absolute():
        logs_root = project_root / logs_root
    run_dir = logs_root / run_id
    run_dir.mkdir(parents=True, exist_ok=True)

    stdout_log = run_dir / "stdout.log"
    stderr_log = run_dir / "stderr.log"
    heartbeat_log = run_dir / "heartbeat.log"
    heartbeat_file = run_dir / "heartbeat.json"
    result_path = run_dir / "result.json"
    meta_path = run_dir / "meta.json"

    state = RunState(args.tail_lines)
    command = build_command(args, heartbeat_file, run_id)
    meta_payload = {
        "run_id": run_id,
        "label": args.label,
        "created_at_utc": now_iso(),
        "command": command,
        "godot_path": str(pathlib.Path(args.godot).resolve()),
        "project_path": str(pathlib.Path(args.project_path).resolve()),
        "script_path": args.script,
        "script_args": args.script_arg,
        "logs_root": str(logs_root.resolve()),
        "run_dir": str(run_dir.resolve()),
        "timeouts": {
            "total_timeout_sec": args.total_timeout_sec,
            "idle_timeout_sec": args.idle_timeout_sec,
            "heartbeat_timeout_sec": args.heartbeat_timeout_sec,
            "grace_period_sec": args.grace_period_sec,
        },
    }
    write_json(meta_path, meta_payload)

    process: subprocess.Popen[str] | None = None
    try:
        process = subprocess.Popen(
            command,
            cwd=str(pathlib.Path(args.project_path).resolve()),
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            bufsize=1,
            creationflags=CREATE_NEW_PROCESS_GROUP,
        )
        meta_payload["pid"] = process.pid
        meta_payload["started_at_utc"] = now_iso()
        write_json(meta_path, meta_payload)
    except Exception as exc:
        state.termination_reason = "launcher_error"
        state.termination_details = {"error": str(exc)}
        result_payload = build_result_payload(args, command, run_id, run_dir, heartbeat_file, None, state)
        result_payload["retention_actions"] = run_retention_maintenance(project_root, run_dir)
        write_json(result_path, result_payload)
        print(f"launcher_error {result_path}")
        return 1

    stdout_thread = threading.Thread(
        target=stream_reader,
        args=(process.stdout, "stdout", state, stdout_log, heartbeat_log),
        daemon=True,
    )
    stderr_thread = threading.Thread(
        target=stream_reader,
        args=(process.stderr, "stderr", state, stderr_log, heartbeat_log),
        daemon=True,
    )
    stdout_thread.start()
    stderr_thread.start()

    monitor_process(args, process, state, heartbeat_file)
    process.wait()
    stdout_thread.join(timeout=2.0)
    stderr_thread.join(timeout=2.0)

    result_payload = build_result_payload(args, command, run_id, run_dir, heartbeat_file, process, state)
    result_payload["retention_actions"] = run_retention_maintenance(project_root, run_dir)
    write_json(result_path, result_payload)
    print(f"{result_payload['status']} {result_path}")
    return 0 if result_payload["status"] == "success" else 1


if __name__ == "__main__":
    sys.exit(main())

