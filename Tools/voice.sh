#!/bin/bash
# Records everything the hidden passcode reading says, using the Mac's British voice.
# Runs on the build machine, so the app never needs the iPhone's own speech engine.
set -euo pipefail
cd "$(dirname "$0")/../Resources"
record() {
  say -v Daniel --file-format=WAVE --data-format=LEI16@22050 -o "voice-$1.wav" "$2"
  seconds=$(afinfo "voice-$1.wav" | awk '/estimated duration/ {print $3}')
  echo "voice-$1 $seconds"
  awk -v s="$seconds" 'BEGIN { exit !(s > 0.2) }' || { echo "voice-$1 is empty"; exit 1; }
}
for digit in 0 1 2 3 4 5 6 7 8 9; do record "$digit" "$digit"; done
record delete "Delete"
record intro "Go to Settings, Screen Time, and stop at the new passcode screen. I'll start in 40 seconds."
record twenty "20 seconds."
record ten "10 seconds."
record start "Type what I say. Starting now."
record again "Now type it again. The wrong digits are different this time."
record finished "Finished. Go back to Takeaway Lock."
