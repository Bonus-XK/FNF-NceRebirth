#!/usr/bin/env python3
"""
Convert FunkinCrew (Funkin v0.8.x) charts into this engine's chart format.

Source: official build's assets/data/songs/<id>/<id>-chart.json + -metadata.json
Output: assets/data/<song>/<song>-<diff>.json  (one file per difficulty)

Our format (flat, one file per difficulty, easy to read and fast to load):
{
  "version": 1,
  "song": "Bopeebo",
  "bpm": 100,
  "speed": 1.3,
  "notes": [ [time_ms, dir, sustain_steps?], ... ]
}
dir: 0-3 = boyfriend (left/down/up/right), 4-7 = opponent.
sustain is in steps (the engine multiplies by stepCrochet), converted
from the official millisecond "l" value using the song BPM.
"""
import json, os, sys, re

SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/fnfcharts/assets/data/songs'
DST = sys.argv[2] if len(sys.argv) > 2 else 'assets/data'

# official song id -> our existing folder name (audio lives there).
# Our engine's data/ folders are lowercase; official uses 'philly-nice'.
def our_name(sid):
    special = {'philly-nice': 'philly'}
    return special.get(sid, sid)

# official id -> the song name used in our audio filenames (e.g. Bopeebo_Inst.ogg)
def audio_name(sid):
    special = {'philly-nice': 'Philly'}
    if sid in special:
        return special[sid]
    return '-'.join(p.capitalize() for p in sid.split('-'))

# only songs whose audio we actually ship (assets/music/<Name>_Inst.ogg)
OUR_SONGS = {
    'bopeebo', 'fresh', 'dadbattle', 'spookeez', 'south', 'monster',
    'pico', 'philly-nice', 'blammed', 'satin-panties', 'high', 'milf',
    'cocoa', 'eggnog', 'winter-horrorland', 'senpai', 'roses', 'thorns',
    'tutorial',
}

def main():
    count = 0
    for sid in sorted(os.listdir(SRC)):
        cpath = os.path.join(SRC, sid, sid + '-chart.json')
        mpath = os.path.join(SRC, sid, sid + '-metadata.json')
        if sid not in OUR_SONGS:
            continue
        if not (os.path.exists(cpath) and os.path.exists(mpath)):
            continue
        chart = json.load(open(cpath))
        meta = json.load(open(mpath))
        bpm = meta.get('timeChanges', [{}])[0].get('bpm', 120)
        step_ms = 60000.0 / bpm / 4.0
        speeds = chart.get('scrollSpeed', {})
        notes_by_diff = chart.get('notes', {})
        if not notes_by_diff:
            continue

        # characters + stage come from the official song metadata
        play = meta.get('playData', {})
        chars = play.get('characters', {})
        stage_id = play.get('stage', 'mainStage')

        folder = our_name(sid)      # lowercase folder, e.g. 'satin-panties'
        song = audio_name(sid)      # audio id, e.g. 'Satin-Panties' / 'Philly'
        outdir = os.path.join(DST, folder)
        os.makedirs(outdir, exist_ok=True)
        for diff, notes in notes_by_diff.items():
            # skip non-standard variations
            if diff not in ('easy', 'normal', 'hard'):
                continue
            out = []
            for n in notes:
                t = n['t']
                d = n['d']
                l = n.get('l', 0)
                if l:
                    # ms -> steps
                    steps = l / step_ms
                    out.append([t, d, round(steps, 4)])
                else:
                    out.append([t, d])
            result = {
                'version': 1,
                'song': song,
                'bpm': (int(bpm) if float(bpm).is_integer() else bpm),
                'speed': speeds.get(diff, 1.0),
                'stage': stage_id,
                'player': chars.get('player', 'bf'),
                'opponent': chars.get('opponent', 'dad'),
                'girlfriend': chars.get('girlfriend', 'gf'),
                'notes': out,
            }
            # normal difficulty has no suffix in this engine's Highscore.formatSong
            suffix = '' if diff == 'normal' else '-' + diff
            outpath = os.path.join(outdir, folder + suffix + '.json')
            with open(outpath, 'w') as f:
                json.dump(result, f, separators=(',', ':'))
            count += 1
        print(f'{sid:18s} -> {song:18s} {len(notes_by_diff)} diffs, bpm={bpm}')
    print(f'converted {count} difficulty files')

if __name__ == '__main__':
    main()
