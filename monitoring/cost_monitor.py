"""
cost_monitor.py
---------------
FinOps monitor for the Snowflake platform. Queries ACCOUNT_USAGE views to
report warehouse credit consumption, flag anomalies vs. a rolling baseline,
and emit a JSON summary suitable for a dashboard or Slack alert.

Runs headless in CI/CD or on a schedule (Snowflake Task / cron). Uses the
shared loader so all auth is env-driven and injection-safe.
"""

from __future__ import annotations

import argparse
import json
import logging
import os
import sys
from datetime import datetime, timezone

logging.basicConfig(level=logging.INFO, format="%(asctime)s | %(levelname)s | %(message)s")
logger = logging.getLogger("cost_monitor")

CREDIT_PRICE_USD = float(os.environ.get("SNOWFLAKE_CREDIT_PRICE_USD", "3.00"))

# Anomaly threshold: flag a warehouse whose 1-day credits exceed
# (baseline_avg * ANOMALY_MULTIPLIER).
ANOMALY_MULTIPLIER = float(os.environ.get("COST_ANOMALY_MULTIPLIER", "2.0"))

CREDITS_BY_WAREHOUSE_SQL = """
SELECT warehouse_name,
       SUM(credits_used) AS credits
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE start_time > DATEADD('day', -%s, CURRENT_TIMESTAMP())
GROUP BY warehouse_name
ORDER BY credits DESC
"""


def collect(lookback_days: int, baseline_days: int) -> dict:
    """Query Snowflake and build a cost report dict."""
    from snowflake_loader import execute  # deferred import (needs connector)

    recent = execute(CREDITS_BY_WAREHOUSE_SQL, [lookback_days])
    baseline = execute(CREDITS_BY_WAREHOUSE_SQL, [baseline_days])

    baseline_daily = {
        row[0]: (float(row[1]) / baseline_days) for row in baseline
    }

    warehouses = []
    total_credits = 0.0
    for name, credits in recent:
        credits = float(credits)
        total_credits += credits
        daily_recent = credits / lookback_days
        base = baseline_daily.get(name, 0.0)
        is_anomaly = base > 0 and daily_recent > base * ANOMALY_MULTIPLIER
        warehouses.append(
            {
                "warehouse": name,
                "credits": round(credits, 2),
                "est_cost_usd": round(credits * CREDIT_PRICE_USD, 2),
                "daily_avg": round(daily_recent, 2),
                "baseline_daily_avg": round(base, 2),
                "anomaly": is_anomaly,
            }
        )

    return {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "lookback_days": lookback_days,
        "total_credits": round(total_credits, 2),
        "total_est_cost_usd": round(total_credits * CREDIT_PRICE_USD, 2),
        "warehouses": warehouses,
        "anomalies_detected": sum(1 for w in warehouses if w["anomaly"]),
    }


def render_table(report: dict) -> str:
    """Human-readable summary table."""
    lines = [
        "Snowflake Cost Report",
        "=" * 68,
        f"{'Warehouse':<28}{'Credits':>10}{'USD':>12}{'Anomaly':>12}",
        "-" * 68,
    ]
    for w in report["warehouses"]:
        flag = "!! YES" if w["anomaly"] else "ok"
        lines.append(f"{w['warehouse']:<28}{w['credits']:>10}{w['est_cost_usd']:>12}{flag:>12}")
    lines.append("-" * 68)
    lines.append(f"{'TOTAL':<28}{report['total_credits']:>10}{report['total_est_cost_usd']:>12}")
    lines.append("=" * 68)
    lines.append(f"Anomalies detected: {report['anomalies_detected']}")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Snowflake FinOps cost monitor")
    parser.add_argument("--lookback-days", type=int, default=1)
    parser.add_argument("--baseline-days", type=int, default=30)
    parser.add_argument("--json", action="store_true", help="Emit JSON only")
    parser.add_argument(
        "--fail-on-anomaly",
        action="store_true",
        help="Exit non-zero if any cost anomaly is detected (for CI gating)",
    )
    args = parser.parse_args(argv)

    try:
        report = collect(args.lookback_days, args.baseline_days)
    except Exception as exc:  # noqa: BLE001
        logger.exception("Cost monitor failed: %s", exc)
        return 1

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print(render_table(report))

    if args.fail_on_anomaly and report["anomalies_detected"] > 0:
        logger.error("Cost anomalies detected - failing as requested")
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
