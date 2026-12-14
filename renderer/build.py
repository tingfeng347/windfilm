"""Shared CMake entry point for native rendering and web capture."""
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys


def find_cmake():
    cmake = shutil.which('cmake')
    if cmake:
        return cmake
    if sys.platform == 'win32':
        root = os.environ.get('ProgramFiles(x86)', r'C:\Program Files (x86)')
        vswhere = Path(root) / 'Microsoft Visual Studio/Installer/vswhere.exe'
        if vswhere.is_file():
            paths = sp.check_output([
                vswhere, '-latest', '-products', '*', '-utf8',
                '-requires', 'Microsoft.VisualStudio.Component.VC.CMake.Project',
                '-find', r'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe',
            ], encoding='utf8')
            for path in paths.splitlines():
                if Path(path).is_file():
                    return path
        raise RuntimeError('找不到 cmake，请在 Visual Studio Installer 中安装适用于 Windows 的 C++ CMake 工具，'
                           '或将 CMake 3.22+ 加入 PATH')
    raise RuntimeError('找不到 cmake，请将 CMake 3.22+ 加入 PATH')


def build_release(source, directory, *options, target=None):
    cmake = find_cmake()
    sp.run([cmake, '-S', source, '-B', directory, '-DCMAKE_BUILD_TYPE=Release', *options], check=True)
    cmd = [cmake, '--build', directory, '--config', 'Release', '--parallel', '4']
    sp.run(cmd + (['--target', target] if target else []), check=True)
