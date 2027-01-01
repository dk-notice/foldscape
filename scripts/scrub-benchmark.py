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

Dense clips (a clip with hundreds or thousands of keys):

    scripts/scrub-benchmark.py --keys 1000              the same two runs on 1000 key times
    scripts/scrub-benchmark.py --scene <file>.foldscape on a saved scene's own clip
    scripts/scrub-benchmark.py --keys 10,100,1000 --timings --out times.txt

`--keys N` repeats the fixed clip's ten keys N / 10 times, 0.05 s apart, every track keyed at
every time, and opens that as a scene file; `--scene` opens a file as it is. On either, an event
can take seconds, so nothing is paced: each event is sent when the app answers again after the
one before (`settle`), and the profiler records until the run's events are done. A third run,
`toggle`, hides and shows the timeline.

`--timings` profiles nothing. It times, from sending a command until the app answers promptly
again: showing and hiding the timeline, moving the cursor with it hidden and showing (between
keys and onto one), selecting, retiming and editing a key, the ruler's zoom buttons, a cursor
move on the zoomed ruler, and how promptly the app answers while it plays; and it reads the
app's memory (`footprint`) with the timeline hidden and showing. One launch per size.

`--curves` shows the Curve Editor in place of the ruler's rows, on the setting it opens with
or on the one named (`--curves fractal.scale`): the profiled runs are then the Curve Editor's
(`scrub` moves the cursor onto keys, `toggle` closes and opens the Curve Editor), and `--timings` adds opening it, cursor moves, selecting and editing a key with it showing,
and a cursor move on the zoomed graph.
"""

import argparse
import collections
import json
import os
import re
import shutil
import signal
import socket
import statistics
import subprocess
import uuid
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


def send(path, command, timeout=300):
    """One command, one reply: the channel closes the connection after each."""
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
        connection.settimeout(timeout)
        connection.connect(path)
        connection.sendall((command + "\n").encode())
        reply = b""
        try:
            while chunk := connection.recv(65536):
                reply += chunk
        except TimeoutError:
            fail(f"'{command}' had no reply in {timeout} s")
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
    keep_window_size(path)


def keep_window_size(path):
    # A window still opening can take back the size it was given: a bigger one lays out more,
    # and a run on it can't be compared with the others.
    for _ in range(20):
        if send(path, "window-size") == WINDOW.replace(" ", "x"):
            return
        send(path, f"window-size {WINDOW}")
        time.sleep(0.25)
    fail(f"the window didn't keep the size {WINDOW}")


SPACING = 0.05  # seconds between a dense clip's key times (Timeline.minimumGap is 0.02)


def open_dense_clip(path, work, count):
    """The fixed clip's ten keys repeated to `count` key times in every track, opened as a file."""
    base, dense = os.path.join(work, "base.foldscape"), os.path.join(work, "dense.foldscape")
    send(path, f"save {base}")
    with open(base) as file:
        scene = json.load(file)
    timeline = scene["timeline"]
    timeline["length"] = max(10, count * SPACING)
    for name, keys in timeline["tracks"].items():
        # Each key differs from the one before it, as in the fixed clip (the ninth and the first too).
        timeline["tracks"][name] = [
            dict(keys[i % len(keys)], id=str(uuid.uuid4()).upper(), time=round(i * SPACING, 4)) for i in range(count)]
    with open(dense, "w") as file:
        json.dump(scene, file)
    open_scene(path, dense)
    counts = {name: track["keys"] for name, track in json.loads(send(path, "timeline info"))["tracks"].items()}
    if set(counts.values()) != {count}:
        fail(f"the dense clip didn't open with {count} keys a track: {counts}")


def open_scene(path, scene):
    for command in (f"window-size {WINDOW}", "mode animate", "inspector on", "browser off",
                    "timeline off", "tab fractal", "denoise off", f"open {scene}", "loop off"):
        send(path, command)
    keep_window_size(path)
    settle(path, "timeline on")


def key_times(path):
    """The key times of the track with the most keys, and that track's name, and the clip's length."""
    info = json.loads(send(path, "timeline info"))
    name = max(info["tracks"], key=lambda track: info["tracks"][track]["keys"])
    if info["tracks"][name]["keys"] < 3:
        fail("the clip has no track with three keys or more: nothing to measure")
    return name, info["tracks"][name]["times"], info["length"], {n: t["keys"] for n, t in info["tracks"].items()}


def settle(path, command):
    """Sends `command`; returns the ms until the app answers promptly again.

    A command's own reply comes before the window redraws for it, so the time that counts runs
    on until a following question (`time`, which changes nothing) is answered within 30 ms,
    twice in a row.
    """
    start = time.monotonic()
    send(path, command)
    quiet, settled = 0, None
    while quiet < 2:
        asked = time.monotonic()
        if asked - start > 900:
            fail(f"after '{command}' the app didn't answer within 30 ms for 15 minutes: is something else using the GPU?")
        send(path, "time")
        if time.monotonic() - asked < 0.03:
            quiet += 1
            settled = settled if settled is not None else asked
        else:
            quiet, settled = 0, None
    return (settled - start) * 1000


def footprint(pid):
    """The app's memory in MB, as Activity Monitor's Memory column counts it."""
    text = subprocess.run(["footprint", str(pid)], capture_output=True, text=True).stdout
    found = re.search(r"Footprint:\s*([\d.]+)\s*(KB|MB|GB)", text)
    if not found:
        return float("nan")
    return float(found.group(1)) * {"KB": 1 / 1024, "MB": 1, "GB": 1024}[found.group(2)]


def between(times, length, share):
    """A time between two keys, about `share` of the way through the clip."""
    i = min(len(times) - 2, int(share * (len(times) - 1)))
    return round((times[i] + times[i + 1]) / 2, 4)


def show_curves(path, parameter):
    """Shows the Curve Editor, on `parameter` if one is named; returns the ms until the app settles."""
    return settle(path, f"curves on {parameter}".rstrip())


def timings(path, pid, curves=None):
    """One line per action: its name and the median and slowest ms of its tries."""
    track, times, length, counts = key_times(path)
    shares = (0.03, 0.47, 0.93, 0.1)
    gaps = [between(times, length, share) for share in shares]
    on_keys = [times[min(len(times) - 2, max(1, int(share * (len(times) - 1))))] for share in shares]
    rows = []

    def measure(name, commands):
        tries = [settle(path, command) for command in commands]
        rows.append((name, statistics.median(tries), max(tries), len(tries)))
        # As it goes: on a clip of thousands of keys a size takes many minutes.
        print(f"  … {name}: {statistics.median(tries):.0f} ms", file=sys.stderr, flush=True)

    settle(path, "timeline off")
    settle(path, f"time {gaps[-1]}")
    hidden = footprint(pid)
    measure("cursor moved, timeline hidden", [f"time {t}" for t in gaps])
    measure("timeline shown", ["timeline on"])
    showing = footprint(pid)
    measure("cursor moved between keys", [f"time {t}" for t in gaps])
    measure("cursor moved onto a key", [f"time {t}" for t in on_keys])
    measure("key selected", [f"key select {track}@{t}" for t in on_keys])
    # A retimed key must land two gaps (0.02 s each) clear of its old moment and of the next key.
    roomy = [i for i in range(1, len(times) - 1) if times[i + 1] - times[i] >= 0.049]
    moves = []
    for i in (roomy[len(roomy) // 5], roomy[len(roomy) * 4 // 5]) if roomy else ():
        there = round(times[i] + 0.025, 4)
        moves += [f"key move {track}@{times[i]} {there}", f"key move {track}@{there} {times[i]}"]
    if moves:
        measure("key retimed", moves)
    if track == "camera":
        measure("key edited", [f'key set camera@{t} {{"camera":{{"yaw":{10 + n}}}}}' for n, t in enumerate(on_keys)])
    measure("ruler zoomed in", ["zoom in"] * 3)
    measure("cursor moved, ruler zoomed in", [f"time {t}" for t in gaps])
    measure("ruler zoomed out", ["zoom out"] * 3)
    send(path, "zoom fit")
    plotted = None
    if curves is not None:
        opened = []
        for _ in range(3):
            opened.append(show_curves(path, curves))
            settle(path, "curves off")
        rows.append(("curve editor opened", statistics.median(opened), max(opened), len(opened)))
        show_curves(path, curves)
        plotted = json.loads(send(path, "timeline info"))["strip"]["curveParameter"]
        measure("cursor moved between keys, curve editor", [f"time {t}" for t in gaps])
        measure("cursor moved onto a key, curve editor", [f"time {t}" for t in on_keys])
        measure("key selected, curve editor", [f"key select {track}@{t}" for t in on_keys])
        if track == "camera":
            measure("key edited, curve editor", [f'key set camera@{t} {{"camera":{{"yaw":{20 + n}}}}}' for n, t in enumerate(on_keys)])
        measure("graph zoomed in", ["zoom in"] * 3)
        measure("cursor moved, graph zoomed in", [f"time {t}" for t in gaps])
        measure("cursor moved onto a key, graph zoomed in", [f"time {t}" for t in on_keys])
        measure("graph zoomed out", ["zoom out"] * 3)
        send(path, "zoom fit")
        measure("curve editor closed", ["curves off"])
    settle(path, "time 0")
    # Playing: how promptly the app answers, and how far the clock got in 3 s.
    send(path, "play")
    began, replies = time.monotonic(), []
    while time.monotonic() - began < 3:
        asked = time.monotonic()
        send(path, "time")
        replies.append((time.monotonic() - asked) * 1000)
        time.sleep(0.1)
    played = float(re.search(r"[\d.]+", send(path, "time")).group(0))
    took = time.monotonic() - began
    settle(path, "pause")
    rows.append(("answer while playing", statistics.median(replies), max(replies), len(replies)))
    measure("timeline hidden", ["timeline off"])
    lines = [f"  keys a track: {counts}; timed on {track}" + (f"; the Curve Editor plots {plotted}" if plotted else ""),
             "     median    slowest  tries  action (ms until the app answers promptly again)"]
    lines += [f"  {median:9.1f}  {slowest:9.1f}  {tries:5}  {name}" for name, median, slowest, tries in rows]
    lines.append(f"  played {played:.2f} s of the clip in {took:.2f} s")
    lines.append(f"  memory: {hidden:.0f} MB with the timeline hidden, {showing:.0f} MB showing")
    return "\n".join(lines)


def settled(path, commands):
    """Sends each command when the app answers again after the one before; returns as `paced`."""
    sent, slowest = 0, 0.0
    for command in commands:
        slowest = max(slowest, settle(path, command))
        sent += 1
    return sent, slowest


def dense_runs(path, events, curves=False):
    """The three profiled runs of a dense clip: each its name, a command to start from, its commands."""
    track, times, length, counts = key_times(path)
    sweep = [between(times, length, (n + 0.5) / events) for n in range(events)]
    if curves:
        # Onto keys: the Curve Editor marks the key at the cursor, so that is the move that costs.
        sweep = [times[min(len(times) - 2, max(1, int((n + 0.5) / events * (len(times) - 1))))] for n in range(events)]
    edited = times[len(times) // 3]
    runs = [("scrub", f"time {times[0]}", [f"time {t}" for t in sweep])]
    if counts.get("shape") == counts[track]:
        runs.append(("drag", f"time {edited}", [f"set Scale = {1.8 + 0.6 * n / events:.4f}" for n in range(events)]))
    elif track == "camera":
        runs.append(("drag", f"time {edited}", [f'key set camera@{edited} {{"camera":{{"yaw":{10 + n}}}}}' for n in range(events)]))
    else:
        print(f"no drag run: the clip's busiest track is {track}, and the run edits a Shape or Camera key", file=sys.stderr)
    toggle = ["curves off", "curves on"] if curves else ["timeline off", "timeline on"]
    return runs + [("toggle", f"time {sweep[0]}", toggle * max(1, events // 4))]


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
    """Records the app while `work()` runs, for `seconds` or (None) until it is done; returns work's result."""
    limit = ["--time-limit", f"{seconds + 3}s"] if seconds else []
    recorder = subprocess.Popen(
        ["xcrun", "xctrace", "record", "--template", "Time Profiler", "--attach", str(pid), *limit, "--output", trace],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    time.sleep(2)  # the recorder takes a moment to attach
    if recorder.poll() is not None:
        fail(f"xctrace didn't start: {recorder.stdout.read().strip()}")
    try:
        result = work()
    finally:
        # Also when the work fails: with no time limit the recorder would go on for good.
        if not seconds:
            recorder.send_signal(signal.SIGINT)  # as Control-C: it finishes the trace and exits
    recorder.wait(timeout=(seconds or 0) + 600)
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
    span = f"in {seconds} s" if seconds else "one at a time"
    lines = [
        f"{name}: {events} events sent {span}, main thread busy {busy / events:.2f} ms an event "
        f"(a 60 Hz screen leaves 16.7 a frame), slowest {'reply' if seconds else 'event'} {slowest:.0f} ms",
        "  ms/event  share  Foldscape function (with what it calls)",
    ]
    for function, weight in inclusive.most_common(top):
        lines.append(f"  {weight / events:8.3f}  {100 * weight / busy:4.0f} %  {function[:150]}")
    return "\n".join(lines)


def launch(app, work):
    """Starts the app with a control channel in `work`; returns the socket's path and the app's pid."""
    control = os.path.join(work, "control.sock")
    subprocess.run(["open", "-n", app, "--args", "--control", control], check=True)
    for _ in range(100):
        if os.path.exists(control):
            break
        time.sleep(0.1)
    else:
        fail("the app didn't open its control channel")
    return control, subprocess.run(["pgrep", "-n", "-x", "Foldscape"], capture_output=True, text=True).stdout.strip()


def quit_app(control):
    # Through the channel, so the app ends cleanly and leaves no crash backup behind.
    try:
        send(control, "quit", timeout=5)
    except (OSError, SystemExit):
        subprocess.run(["pkill", "-x", "Foldscape"])
    for _ in range(50):
        if subprocess.run(["pgrep", "-x", "Foldscape"], capture_output=True).returncode != 0:
            return
        time.sleep(0.1)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--app", default=os.path.join(ROOT, "build/Build/Products/Debug/Foldscape.app"))
    parser.add_argument("--seconds", type=int, default=6, help="length of each run on the fixed clip (default 6)")
    parser.add_argument("--rate", type=int, default=RATE, help=f"events a second on the fixed clip (default {RATE})")
    parser.add_argument("--top", type=int, default=30, help="functions listed per run (default 30)")
    parser.add_argument("--label", default="", help="a name printed with the result")
    parser.add_argument("--out", help="also write the report to this file")
    parser.add_argument("--keep-traces", metavar="FOLDER", help="keep the .trace files here")
    parser.add_argument("--keys", default="10", help="key times in the clip, or several sizes with commas (default 10, the fixed clip)")
    parser.add_argument("--scene", help="a .foldscape file to open in place of the built clip")
    parser.add_argument("--events", type=int, default=8, help="events per profiled run of a dense clip or a scene (default 8)")
    parser.add_argument("--timings", action="store_true", help="time each action, with no profiler")
    parser.add_argument("--curves", nargs="?", const="", metavar="SETTING",
                        help="show the Curve Editor, on the setting it opens with or the one named (camera.yaw)")
    arguments = parser.parse_args()

    if not os.path.isdir(arguments.app):
        fail(f"no app at {arguments.app}: build it first (docs/howto.md, \"Build and run\")")
    if subprocess.run(["pgrep", "-x", "Foldscape"], capture_output=True).returncode == 0:
        fail("a Foldscape is running: quit it first")
    if arguments.scene and not os.path.isfile(arguments.scene):
        fail(f"no scene at {arguments.scene}")
    sizes = [None] if arguments.scene else [int(size) for size in arguments.keys.split(",")]
    if any(size is not None and (size < 10 or size % 10) for size in sizes):
        fail("--keys takes tens: 10, 100, 1000")

    sections = []

    def finished(section):
        # Printed and written as it goes: a later size that fails must not lose this one.
        sections.append(section)
        print(section + "\n", flush=True)
        if arguments.out:
            with open(arguments.out, "w") as file:
                file.write("\n\n".join(sections) + "\n")

    finished(f"scrub-benchmark {arguments.label}".rstrip() + f" ({os.path.relpath(arguments.app, ROOT)})")
    for size in sizes:
        work = tempfile.mkdtemp(prefix="foldscape-scrub-")
        control, pid = launch(arguments.app, work)
        try:
            if arguments.scene:
                open_scene(control, os.path.abspath(arguments.scene))
                clip = os.path.basename(arguments.scene)
            else:
                build_clip(control)
                if size != 10:
                    open_dense_clip(control, work, size)
                clip = f"{size} key times"
            fixed = size == 10 and not arguments.timings
            if arguments.timings:
                finished(f"{clip}\n" + timings(control, pid, arguments.curves))
                continue
            if arguments.curves is not None:
                show_curves(control, arguments.curves)
                clip += f", Curve Editor on {json.loads(send(control, 'timeline info'))['strip']['curveParameter']}"
            if fixed:
                count = arguments.seconds * arguments.rate
                runs = (("scrub", "time 0.05", scrub_commands(count, arguments.rate)), ("drag", "time 3", drag_commands(count, arguments.rate)))
            else:
                runs = dense_runs(control, arguments.events, arguments.curves is not None)
            for name, prepare, commands in runs:
                settle(control, prepare)
                time.sleep(1)  # let the picture settle, so the run starts from rest
                trace = os.path.join(work, f"{name}.trace")
                seconds = arguments.seconds if fixed else None
                work_of_run = (lambda: paced(control, commands, arguments.rate)) if fixed else (lambda: settled(control, commands))
                events, slowest = profile(pid, seconds, trace, work_of_run)
                finished(report(f"{clip}, {name}" if not fixed else name, events, slowest, seconds,
                                main_thread_samples(trace), arguments.top))
                if arguments.keep_traces:
                    os.makedirs(arguments.keep_traces, exist_ok=True)
                    kept = os.path.join(arguments.keep_traces, f"{clip.replace(' ', '-')}-{name}.trace")
                    shutil.rmtree(kept, ignore_errors=True)
                    shutil.move(trace, kept)
        finally:
            quit_app(control)
            shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    main()
