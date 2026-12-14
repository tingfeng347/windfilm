"""Refresh the standalone HTML examples linked from both READMEs."""
from pathlib import Path
from tempfile import TemporaryDirectory

import render
from .export import export


def main():
    sources = {
        **{name: render.FILMS / name for name in
           ('last-jump', 'sunrise-mechanic', 'before-rain', 'knock-back')},
        'transit': render.ROOT / '.agents/skills/windfilm/assets',
    }
    assets = render.ROOT / 'assets'
    with TemporaryDirectory(dir=assets) as folder:
        pages = {name: export(source, Path(folder) / name, None, render.dimensions, demo=True)
                 for name, source in sources.items()}
        for name, page in pages.items():
            target = assets / f'{name}.html'
            page.replace(target)
            print(target)


if __name__ == '__main__':
    main()
