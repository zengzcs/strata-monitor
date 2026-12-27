# Strata Monitor

A KDE Plasma 6 panel widget (plasmoid) that monitors the **Strata** inference
server over its HTTP JSON metrics endpoint, styled after the systemmonitor
(ksysguard) compact face: thin colored bars next to small value readouts.

## Panel (compact) view

Two rows of five cells, each cell a thin colored vertical bar plus a compact
value. Bar colors follow thresholds (green < 60%, orange < 85%, red >= 85%;
temperature uses 65/85 °C):

| Row | Cells |
| --- | ----- |
| 1 | GPU % · GPU temp · GPU power · VRAM used/total · PCIe→GPU (MB/s) |
| 2 | CPU % · RAM used/total · tok/s · prefill t/s · engine state (incl. queue) |

State badge: `idle` green, queued orange, generating magenta, offline red.

![Panel compact view](docs/panel-compact.png)

## Expanded view

Click the widget for a detail card: exact VRAM/RAM values, PCIe both
directions, cache hit, request count, hardware names, plus two sparklines
(GPU % and tok/s over the last 60 samples from the metrics history).

![Expanded view](docs/expanded.png)

## Implementation

- Pure QML — no Python/backend helper, no shell scripts.
- Polls the metrics URL with `XmlHttpRequest` on a `Timer` (default 1 s,
  configurable 250–60000 ms); asynchronous, never blocks the UI.
- Compact-face geometry derives only from the panel-assigned size (no binding
  loops); cells elide when the widget is narrower than their content.

## Install

```sh
mkdir -p ~/.local/share/plasma/plasmoids/com.zcs.strata-monitor
cp -r package/* ~/.local/share/plasma/plasmoids/com.zcs.strata-monitor/
kquitapp6 plasmashell && setsid nohup plasmashell >/dev/null 2>&1 &
```

`plasmapkg2` is not required. Note: plasmashell caches compiled QML in-process,
so after editing the widget **restart plasmashell** for changes to apply.

Then right-click the panel → *Add Widgets* → search for "Strata".

## Configuration

Right-click the widget → *Configure*:

- **Metrics URL** — default `http://192.168.1.100:8080/metrics`
- **Refresh (ms)** — default 1000

## Metrics endpoint

The widget expects a JSON object (as served by Strata) with, among others:

- `hardware`: `gpu_util`, `gpu_temp`, `gpu_power`, `gpu_power_limit`,
  `gpu_mem_used`, `gpu_mem_total`, `cpu`, `ram_used`, `ram_total`,
  `gpu_pcie_rx_mb`, `gpu_pcie_tx_mb`, `prefill_tok_s_mean`, `tok_s`
- `live`: `state`, `queued`, `tok_s`, `prefill_tok_s_mean`
- `history`: per-sample arrays (`gpu_util`, `tok_s`, …)
- `hardware_static`, `totals`, `conversation_cache`

Missing fields degrade to `–` placeholders; an unreachable endpoint turns the
widget gray/red instead of crashing.

## License

MIT — see [LICENSE](LICENSE).

## Authors

- zcs
- Qwen4