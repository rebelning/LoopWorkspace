#!/usr/bin/env python3
"""Compile actual heartbeat scheduling and launch gating sources, without BLE or devices."""
import pathlib
import subprocess
import tempfile

root = pathlib.Path(__file__).resolve().parents[1]
sources = [root / 'LoopKit/LoopKit/DeviceManager/CGMHeartbeatScheduler.swift',
           root / 'Loop/Loop/Managers/LoopAppLaunchState.swift',
           root / 'Tests/CGMHeartbeat/main.swift']
with tempfile.TemporaryDirectory(prefix='loop-heartbeat-') as directory:
    binary = pathlib.Path(directory) / 'heartbeat-tests'
    subprocess.run(['xcrun', 'swiftc', *map(str, sources), '-o', str(binary)], check=True)
    subprocess.run([str(binary)], check=True)
