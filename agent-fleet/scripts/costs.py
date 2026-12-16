"""Estimate a full month with the fleet as it exists in Hetzner."""

import json
import os
import subprocess
from decimal import Decimal
from urllib.request import Request, urlopen


def resources(kind, *filters):
    data = subprocess.check_output(
        ["hcloud", kind, "list", "--selector", "fleet=agent-fleet", *filters, "-o", "json"]
    )
    return json.loads(data, parse_float=Decimal)


def pricing():
    # hcloud lists server prices but omits storage and primary IP rates.
    request = Request(
        "https://api.hetzner.cloud/v1/pricing",
        headers={"Authorization": "Bearer " + os.environ["HCLOUD_TOKEN"]},
    )
    with urlopen(request, timeout=15) as response:
        return json.load(response)["pricing"]


def monthly(prices, location):
    for price in prices:
        if price["location"] == location:
            return Decimal(price["price_monthly"]["gross"])
    raise ValueError(f"No monthly rate for {location}")


def report(servers, volumes, snapshots, rates):
    lines = [f"Hetzner fleet estimate ({rates['currency']}/month, gross)", ""]

    def row(label, amount):
        lines.append(f"{label:<38} {amount:>10,.2f}")

    running = other = addresses = backups = Decimal(0)
    ip_rates = {ip["type"]: ip["prices"] for ip in rates["primary_ips"]}
    for server in sorted(servers, key=lambda s: (len(s["name"]), s["name"])):
        location = server["location"]["name"]
        model = server["server_type"]
        price = monthly(model["prices"], location)
        row(f"{server['name']:<12} {model['name']:<8} {server['status']}", price)
        if server["status"] == "running":
            running += price
        else:
            # Hetzner charges for a powered-off server until deletion.
            other += price
        if server["public_net"]["ipv4"]:
            addresses += monthly(ip_rates["ipv4"], location)
        if server["backup_window"]:
            backups += price * Decimal(rates["server_backup"]["percentage"]) / 100

    volume_gb = sum(v["size"] for v in volumes)
    snapshot_gb = sum(s["image_size"] for s in snapshots)
    volume_cost = volume_gb * Decimal(rates["volume"]["price_per_gb_month"]["gross"])
    snapshot_cost = snapshot_gb * Decimal(rates["image"]["price_per_gb_month"]["gross"])

    lines.append("")
    row("Running servers", running)
    if other:
        row("Other billable servers", other)
    row("Primary IPv4 addresses", addresses)
    if backups:
        row("Automatic backups", backups)
    row(f"Volumes ({volume_gb} GB)", volume_cost)
    row(f"Snapshots ({snapshot_gb:.2f} GB)", snapshot_cost)
    lines.append("-" * 49)
    row("Estimated monthly total", running + other + addresses + backups + volume_cost + snapshot_cost)
    lines.append("Assumes unchanged resources. Excludes traffic overages.")
    return "\n".join(lines)


if __name__ == "__main__":
    try:
        servers = resources("server")
        volumes = resources("volume")
        snapshots = resources("image", "--type", "snapshot")
        print(report(servers, volumes, snapshots, pricing()))
    except (OSError, subprocess.CalledProcessError, KeyError, ValueError, TypeError) as error:
        raise SystemExit(f"Cannot estimate fleet costs. {error}")
