#!/usr/bin/env python3
"""Measures what the main thread does while a keyed scene is scrubbed and edited.

    scripts/scrub-benchmark.py                    both runs, 6 s each, on the Debug build
    scripts/scrub-benchmark.py --seconds 10 --label mine --out result.txt
    scripts/scrub-benchmark.py --app <path>/Foldscape.app --top 40

It starts Foldscape with its control channel (docs/features/control-channel.md), builds a fixed
clip (10 keys, one a second, every track keyed and changing at every key), then, 5 times a
second, with the inspector's Fractal tab and the timeline showing:

    scrub   moves the cursor back and forth over the clip, mostly between keys
    drag    sets Scale on the key at 3 s, as a drag on its number tile would

While each run lasts, Instruments' Time Profiler (`xctrace`) samples the app once a
millisecond. The report gives the main thread's busy time per event, and where it went: for each
of Foldscape's own functions, the time spent in it and everything it called. A function high in
the list that should not run per event is what to fix.

The rate is slow on purpose: the app must finish one event's redraw before the next arrives, or
the time per event only measures how far behind it fell (at 60 a second one Debug build read
about 25 ms an event and at 20 about 70, where 5 a second showed over 100). A result near
1000 / rate means it fell behind and is too low: lower `--rate`. An event's time includes the
frames that draw the picture again after it, so compare runs at one rate only.

The events come through the control channel, not the mouse, so they are the same every run; what
a real drag adds (the gesture's own work) is not measured. Build the app first (docs/howto.md,
"Build and run"). No other Foldscape may be running. The window comes to the front: one behind
others is drawn less often by macOS.
"""

import argparse
import collections
import json
import os
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ElementTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RATE = 5  # events a second, unless --rate says otherwise
WINDOW = "1440 930"  # the window's size in points, the same every run


def fail(message):
    print(f"scrub-benchmark: {message}", file=sys.stderr)
    sys.exit(1)


def send(path, command, timeout=30):
    """One command, one reply: the channel closes the connection after each."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.settimeout(timeout)
        connection.connect(path)
        connection.sendall((command + "\n").encode())
        reply = b""
        while chunk := connection.recv(65536):
            reply += chunk
    reply = reply.decode().strip()
    if reply.startswith("error:"):
        fail(f"'{command}' → {reply}")
    return reply


def build_clip(path):
    """Ten keys a second apart, each changing a value of every track."""
    for command in (f"window-size {WINDOW}", "mode animate", "inspector on", "browser off",
                    "timeline on", "tab fractal", "denoise off", "length 10"):
        send(path, command)
    for i in range(10):
        edit = {
            "camera": {"yaw": -126 + 8 * i},
            "placement": {"size": 1 + 0.02 * i},
            "fractal": {"scale": 2 + 0.02 * i},
            "material": {"roughness": 0.3 + 0.05 * i},
            "lighting": {"sunAzimuth": 30 + 5 * i, "skyBrightness": 1 + 0.05 * i},
            "lens": {"aperture": 0.002 * i},
            "post": {"exposure": 0.05 * i},
        }
        send(path, f"key add all@{i} {json.dumps(edit, separators=(',', ':'))}")
    keys = json.loads(send(path, "timeline info"))["tracks"]
    short = [name for name, track in keys.items() if track["keys"] != 10]
    if short:
        fail(f"the clip wasn't built: tracks without 10 keys: {', '.join(short)}")
    # A window still opening can take back the size it was given: a bigger one lays out more,
    # and a run on it can't be compared with the others.
    for _ in range(20):
        if send(path, "window-size") == WINDOW.replace(" ", "x"):
            return
        send(path, f"window-size {WINDOW}")
        time.sleep(0.25)
    fail(f"the window didn't keep the size {WINDOW}")


def scrub_commands(count, rate):
    """A triangle sweep of the cursor between 0.05 s and 8.95 s, 3 s each way."""
    for n in range(count):
        phase = (n / (3 * rate)) % 2
        yield f"time {0.05 + 8.9 * (phase if phase <= 1 else 2 - phase):.4f}"


def drag_commands(count, rate):
    """Scale swept between 1.8 and 2.4, a second each way."""
    for n in range(count):
        phase = (n / rate) % 2
        yield f"set Scale = {1.8 + 0.6 * (phase if phase <= 1 else 2 - phase):.4f}"


def paced(path, commands, rate):
    """Sends the commands at `rate` a second; returns how many, and the slowest reply in ms."""
    start, sent, slowest = time.monotonic(), 0, 0.0
    for command in commands:
        due = start + sent / rate
        if (wait := due - time.monotonic()) > 0:
            time.sleep(wait)
        before = time.monotonic()
        send(path, command)
        slowest = max(slowest, (time.monotonic() - before) * 1000)
        sent += 1
    return sent, slowest


def profile(pid, seconds, trace, work):
    """Records the app for `seconds` while `work()` runs; returns work's result."""
    recorder = subprocess.Popen(
        ["xcrun", "xctrace", "record", "--template", "Time Profiler", "--attach", str(pid),
         "--time-limit", f"{seconds + 3}s", "--output", trace],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    time.sleep(2)  # the recorder takes a moment to attach
    if recorder.poll() is not None:
        fail(f"xctrace didn't start: {recorder.stdout.read().strip()}")
    result = work()
    recorder.wait(timeout=seconds + 120)
    if not os.path.exists(trace):
        fail(f"xctrace left no trace: {recorder.stdout.read().strip()}")
    return result


def main_thread_samples(trace):
    """Each main-thread sample of a trace as (weight in ms, its Foldscape functions)."""
    exported = subprocess.run(
        ["xcrun", "xctrace", "export", "--input", trace, "--xpath",
         '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]'],
        capture_output=True, text=True)
    if exported.returncode != 0:
        fail(f"xctrace export failed: {exported.stderr.strip()}")
    # The export writes an element in full once, with an id, and as <… ref="id"/> after that.
    by_id = {}
    root = ElementTree.fromstring(exported.stdout)
    for element in root.iter():
        if "id" in element.attrib:
            by_id[element.attrib["id"]] = element

    def whole(element):
        return by_id[element.attrib["ref"]] if "ref" in element.attrib else element

    samples = []
    for row in root.iter("row"):
        thread, weight = row.find("thread"), row.find("weight")
        backtrace = row.find("tagged-backtrace")
        if thread is None or weight is None or backtrace is None:
            continue
        if "Main Thread" not in whole(thread).attrib.get("fmt", ""):
            continue
        ours = set()
        for frame in whole(backtrace).findall("frame"):
            frame = whole(frame)
            binary = frame.find("binary")
            # A Debug build keeps its code in Foldscape.debug.dylib.
            if binary is not None and whole(binary).attrib.get("name", "").startswith("Foldscape"):
                ours.add(frame.attrib.get("name", "?"))
        samples.append((int(whole(weight).text) / 1e6, ours))
    return samples


def report(name, events, slowest, seconds, samples, top):
    busy = sum(weight for weight, _ in samples)
    inclusive = collections.Counter()
    for weight, functions in samples:
        for function in functions:
            inclusive[function] += weight
    lines = [
        f"{name}: {events} events sent in {seconds} s, main thread busy {busy / events:.2f} ms an event "
        f"(a 60 Hz screen leaves 16.7 a frame), slowest reply {slowest:.0f} ms",
        "  ms/event  share  Foldscape function (with what it calls)",
    ]
    for function, weight in inclusive.most_common(top):
        lines.append(f"  {weight / events:8.3f}  {100 * weight / busy:4.0f} %  {function[:150]}")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--app", default=os.path.join(ROOT, "build/Build/Products/Debug/Foldscape.app"))
    parser.add_argument("--seconds", type=int, default=6, help="length of each run (default 6)")
    parser.add_argument("--rate", type=int, default=RATE, help=f"events a second (default {RATE})")
    parser.add_argument("--top", type=int, default=30, help="functions listed per run (default 30)")
    parser.add_argument("--label", default="", help="a name printed with the result")
    parser.add_argument("--out", help="also write the report to this file")
    parser.add_argument("--keep-traces", metavar="FOLDER", help="keep the two .trace files here")
    arguments = parser.parse_args()

    if not os.path.isdir(arguments.app):
        fail(f"no app at {arguments.app}: build it first (docs/howto.md, \"Build and run\")")
    if subprocess.run(["pgrep", "-x", "Foldscape"], capture_output=True).returncode == 0:
        fail("a Foldscape is running: quit it first")

    work = tempfile.mkdtemp(prefix="foldscape-scrub-")
    control = os.path.join(work, "control.sock")
    subprocess.run(["open", "-n", arguments.app, "--args", "--control", control], check=True)
    try:
        for _ in range(100):
            if os.path.exists(control):
                break
            time.sleep(0.1)
        else:
            fail("the app didn't open its control channel")
        pid = subprocess.run(["pgrep", "-n", "-x", "Foldscape"], capture_output=True, text=True).stdout.strip()
        build_clip(control)
        count = arguments.seconds * arguments.rate
        sections = [f"scrub-benchmark {arguments.label}".rstrip() + f" ({os.path.relpath(arguments.app, ROOT)})"]
        for name, prepare, commands in (("scrub", "time 0.05", scrub_commands), ("drag", "time 3", drag_commands)):
            send(control, prepare)
            time.sleep(1)  # let the picture settle, so the run starts from rest
            trace = os.path.join(work, f"{name}.trace")
            events, slowest = profile(pid, arguments.seconds, trace, lambda: paced(control, commands(count, arguments.rate), arguments.rate))
            sections.append(report(name, events, slowest, arguments.seconds, main_thread_samples(trace), arguments.top))
            if arguments.keep_traces:
                os.makedirs(arguments.keep_traces, exist_ok=True)
                shutil.move(trace, os.path.join(arguments.keep_traces, f"{name}.trace"))
        text = "\n\n".join(sections)
        print(text)
        if arguments.out:
            with open(arguments.out, "w") as file:
                file.write(text + "\n")
    finally:
        # Through the channel, so the app ends cleanly and leaves no crash backup behind.
        try:
            send(control, "quit", timeout=5)
        except (OSError, SystemExit):
            subprocess.run(["pkill", "-x", "Foldscape"])
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
