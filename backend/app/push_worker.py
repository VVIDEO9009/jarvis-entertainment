"""Polling worker for the durable push-notification outbox.

Run as a separate backend worker process:
    python -m app.push_worker
"""
import os
import signal
import time

from .push_delivery import process_outbox_batch

_running = True


def _stop(*_args):
    global _running
    _running = False


def main():
    global _running
    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)
    poll_seconds = max(1, int(os.getenv("PUSH_WORKER_POLL_SECONDS", "5")))
    batch_size = max(1, min(100, int(os.getenv("PUSH_WORKER_BATCH_SIZE", "25"))))
    while _running:
        counts = process_outbox_batch(batch_size)
        # A retry is scheduled in the future; avoid a tight loop while waiting.
        if counts["retry_scheduled"] or counts["failed"] or not any(counts.values()):
            time.sleep(poll_seconds)


if __name__ == "__main__":
    main()
