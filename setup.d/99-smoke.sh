#!/bin/bash
# 99-smoke.sh — final health gate: run the brew-breakage canary.
exec bash "$HOME/sensory-engine/bin/smoke.sh"
