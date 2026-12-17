"""Compare DC readings against per-rail voltage windows in a CSV file."""
import argparse
import csv
from decimal import Decimal, InvalidOperation
from pathlib import Path

FIELDS = ["rail", "nominal_v", "tolerance_v", "measured_v"]


def check(stream):
    reader = csv.reader(stream, strict=True)
    if next(reader, None) != FIELDS:
        raise ValueError("expected header " + ",".join(FIELDS))
    results = []
    for row in reader:
        if len(row) != 4 or not row[0].strip():
            raise ValueError(f"line {reader.line_num}: expected rail and three voltages")
        try:
            nominal, tolerance, measured = map(Decimal, row[1:])
        except InvalidOperation as exc:
            raise ValueError(f"line {reader.line_num}: invalid voltage") from exc
        if not all(v.is_finite() and abs(v) <= 100 for v in (nominal, tolerance, measured)):
            raise ValueError(f"line {reader.line_num}: expected finite values within ±100 V")
        if tolerance < 0:
            raise ValueError(f"line {reader.line_num}: negative tolerance")
        delta = measured - nominal
        results.append((row[0].strip(), measured, delta, abs(delta) <= tolerance))
    if not results:
        raise ValueError("no voltage readings")
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv_file", type=Path)
    args = parser.parse_args()
    try:
        with args.csv_file.open(encoding="utf-8-sig", newline="") as stream:
            results = check(stream)
    except (OSError, ValueError, csv.Error) as exc:
        parser.error(str(exc))
    for rail, measured, delta, passed in results:
        print(f"{'PASS' if passed else 'FAIL'}  {rail:<10}  {measured} V  ({delta:+} V)")
    return 0 if all(row[-1] for row in results) else 1


if __name__ == "__main__":
    raise SystemExit(main())
