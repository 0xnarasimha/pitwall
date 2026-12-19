"""Run the opt-in launcher benchmark with a private bus, profile and display."""
from pathlib import Path
import tempfile
from capture import run_offscreen


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        output = run_offscreen(Path(tmp), "bench.qml", 105, PITWALL_BENCH="1")
        if "DONE" not in output:
            raise SystemExit("Benchmark did not finish")
