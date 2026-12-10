"""Tests for scripts/patch-summary. Run with: python3 -m pytest tests/unit"""

import importlib.machinery
import importlib.util
import json
from pathlib import Path

import pytest

SCRIPT = Path(__file__).resolve().parents[2] / "scripts" / "patch-summary"


def _load():
    loader = importlib.machinery.SourceFileLoader("patch_summary", str(SCRIPT))
    spec = importlib.util.spec_from_loader("patch_summary", loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


ps = _load()


def report(host, status="ok", **kw):
    base = {
        "host": host,
        "status": status,
        "pending_before": 3,
        "pending_after": 0,
        "changed_count": 3,
        "rebooted": False,
        "reboot_pending": False,
        "kernel_after": "6.1.0",
    }
    base.update(kw)
    return base


def write(run_dir, *reports):
    run_dir.mkdir(parents=True, exist_ok=True)
    for r in reports:
        (run_dir / f"{r['host']}.json").write_text(json.dumps(r), encoding="utf-8")
    return run_dir


def test_all_ok_exits_zero(tmp_path, capsys):
    run = write(tmp_path / "run", report("a"), report("b", rebooted=True))
    assert ps.main([str(run)]) == 0
    out = capsys.readouterr().out
    assert "2 host(s): 2 ok" in out
    assert "6 package change(s), 1 rebooted" in out


def test_failed_host_exits_one_and_is_listed_first(tmp_path, capsys):
    run = write(
        tmp_path / "run",
        report("a"),
        report("z", status="failed", failed_task="Wait for the health URL", error="503"),
    )
    assert ps.main([str(run)]) == 1
    out = capsys.readouterr().out
    lines = out.splitlines()
    assert lines[1].startswith("z ")
    assert "z: failed at Wait for the health URL: 503" in out


def test_skipped_and_check_are_not_failures(tmp_path):
    run = write(tmp_path / "run", report("a", status="skipped"), report("b", status="check"))
    assert ps.main([str(run)]) == 0


def test_unknown_status_counts_as_failed(tmp_path):
    run = write(tmp_path / "run", report("a", status="weird"))
    summary = ps.summarise(ps.load_reports(run))
    assert summary["failed"] == ["a"]
    assert summary["counts"]["failed"] == 1


def test_reboot_pending_only_fails_when_asked(tmp_path):
    run = write(tmp_path / "run", report("a", reboot_pending=True))
    assert ps.main([str(run)]) == 0
    assert ps.main([str(run), "--fail-on-reboot-pending"]) == 3


def test_expected_host_without_report_fails(tmp_path, capsys):
    run = write(tmp_path / "run", report("a"))
    expect = tmp_path / "hosts.txt"
    expect.write_text("# fleet\na\nb\n\n", encoding="utf-8")
    assert ps.main([str(run), "--expect", str(expect)]) == 1
    assert "no report from: b" in capsys.readouterr().out


def test_json_output(tmp_path, capsys):
    run = write(tmp_path / "run", report("a", reboot_pending=True), report("b", status="failed"))
    assert ps.main([str(run), "--json"]) == 1
    data = json.loads(capsys.readouterr().out)
    assert data["hosts"] == 2
    assert data["failed"] == ["b"]
    assert data["reboot_pending"] == ["a"]


def test_missing_dir_and_empty_dir_exit_two(tmp_path):
    assert ps.main([str(tmp_path / "nope")]) == 2
    (tmp_path / "empty").mkdir()
    assert ps.main([str(tmp_path / "empty")]) == 2


@pytest.mark.parametrize("content", ["not json", "[]", '{"host": "a"}'])
def test_bad_report_exits_two(tmp_path, content):
    run = tmp_path / "run"
    run.mkdir()
    (run / "a.json").write_text(content, encoding="utf-8")
    assert ps.main([str(run)]) == 2


def test_nulls_render_as_dash():
    table = ps.render_table([report("a", status="skipped", pending_after=None, kernel_after=None)])
    row = table.splitlines()[1].split()
    assert row[0] == "a"
    assert row[4] == "-"
    assert row[-1] == "-"
