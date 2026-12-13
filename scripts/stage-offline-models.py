#!/usr/bin/env python3
"""Stage Core ML folders as optional resources for a fully offline install."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import tempfile

ROOT = Path(__file__).resolve().parent.parent
STAGING = ROOT / 'OfflineModels'


def gigaam_files(source):
    manifest = ROOT / 'OpenDictation/Resources/GigaAMV3Manifest.json'
    for entry in json.loads(manifest.read_text())['files']:
        path = source / entry['path']
        with path.open('rb') as handle:
            digest = hashlib.file_digest(handle, 'sha256').hexdigest()
        if path.stat().st_size != entry['size'] or digest != entry['sha256']:
            raise ValueError(f'GigaAM file does not match the pinned manifest: {path}')
        yield entry['path']


def parakeet_files(source):
    for part in ('Preprocessor', 'Encoder', 'Decoder', 'JointDecisionv3'):
        folder = source / f'{part}.mlmodelc'
        for expected in ('coremldata.bin', 'model.mil', 'weights/weight.bin', 'analytics/coremldata.bin'):
            if (folder / expected).stat().st_size == 0:
                raise ValueError(f'Empty Parakeet file: {folder / expected}')
        yield from (path.relative_to(source) for path in sorted(folder.rglob('*')) if path.is_file())
    vocabulary = source / 'parakeet_vocab.json'
    if not json.loads(vocabulary.read_text()):
        raise ValueError(f'Empty Parakeet vocabulary: {vocabulary}')
    yield vocabulary.name


def stage(source, name, validate):
    destination = STAGING / name
    if destination.exists():
        list(validate(destination))
        print(f'{destination} is already staged')
        return
    files = list(validate(source))
    STAGING.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=STAGING) as scratch:
        staged = Path(scratch) / name
        for filename in files:
            target = staged / filename
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / filename, target)
        staged.rename(destination)
    print(f'Staged {name} in {destination}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--gigaam', type=Path, help='folder containing the pinned GigaAM v3 files')
    parser.add_argument('--parakeet', type=Path, help='folder containing the four Parakeet v3 models and vocabulary')
    args = parser.parse_args()
    if args.gigaam is None and args.parakeet is None:
        parser.error('provide at least one model folder')
    try:
        if args.gigaam:
            stage(args.gigaam, 'GigaAMV3', gigaam_files)
        if args.parakeet:
            stage(args.parakeet, 'ParakeetV3', parakeet_files)
    except (OSError, ValueError) as error:
        parser.exit(1, f'{error}\n')


if __name__ == '__main__':
    main()
