"""Unit tests for export_tableau.py, on a tiny in-memory database."""

import duckdb
import pytest

import export_tableau as ex


def test_export_names_are_unique_and_keys_named_in_sql():
    names = [e.name for e in ex.EXPORTS]
    assert len(names) == len(set(names))
    for e in ex.EXPORTS:
        for key in e.keys:
            assert key in e.sql, f"{e.name}: key {key} not selected"


def test_export_all_writes_csv(tmp_path, monkeypatch):
    con = duckdb.connect()
    con.execute("CREATE TABLE t AS SELECT 'CHI' AS club_id, 1 AS n")
    monkeypatch.setattr(ex, "EXPORTS", [ex.Export("toy", "club", ("club_id",), "SELECT * FROM t")])
    assert ex.export_all(con, tmp_path) == {"toy": 1}
    assert (tmp_path / "toy.csv").read_text() == "club_id,n\nCHI,1\n"


def test_export_all_refuses_empty_export(tmp_path, monkeypatch):
    con = duckdb.connect()
    con.execute("CREATE TABLE t (club_id VARCHAR)")
    monkeypatch.setattr(ex, "EXPORTS", [ex.Export("toy", "club", ("club_id",), "SELECT * FROM t")])
    with pytest.raises(ValueError, match="no rows"):
        ex.export_all(con, tmp_path)


def test_export_all_refuses_missing_key(tmp_path, monkeypatch):
    con = duckdb.connect()
    con.execute("CREATE TABLE t AS SELECT 1 AS n")
    monkeypatch.setattr(ex, "EXPORTS", [ex.Export("toy", "club", ("club_id",), "SELECT * FROM t")])
    with pytest.raises(KeyError, match="club_id"):
        ex.export_all(con, tmp_path)
