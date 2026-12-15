"""Resolve a film's procedural models for native rendering, web capture and --resume."""
from dataclasses import dataclass
import json
from pathlib import Path
import re
import sys
from tempfile import NamedTemporaryFile

# Model ids become C++ namespaces and material slots become enumerators.
CPP_KEYWORDS = set("""
alignas alignof and and_eq asm auto bitand bitor bool break case catch char char8_t char16_t char32_t
class compl concept const consteval constexpr constinit const_cast continue co_await co_return co_yield
decltype default delete do double dynamic_cast else enum explicit export extern false float for friend
goto if inline int long mutable namespace new noexcept not not_eq nullptr operator or or_eq private
protected public register reinterpret_cast requires return short signed sizeof static static_assert
static_cast struct switch template this thread_local throw true try typedef typeid typename union
unsigned using virtual void volatile wchar_t while xor xor_eq
""".split())


def read_json(path):
    def unique(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f'重复字段 {key}')
            result[key] = value
        return result

    try:
        return json.loads(path.read_text(encoding='utf8'), object_pairs_hook=unique)
    except ValueError as exc:
        raise ValueError(f'{path}: {exc}') from exc


def relative(folder, name):
    if not isinstance(name, str) or not re.fullmatch(r'[\w./-]+', name):
        raise ValueError(f'资源路径无效 {name!r}')
    try:
        path = (folder / name).resolve()
    except RuntimeError as exc:
        raise ValueError(f'资源路径循环 {name!r}') from exc
    if Path(name).is_absolute() or '..' in Path(name).parts or not path.is_relative_to(folder):
        raise ValueError(f'资源路径越界 {name!r}')
    return path


def strings(values, field, pattern=None):
    if not isinstance(values, list) or not all(
            isinstance(s, str) and s and (not pattern or re.fullmatch(pattern, s)) for s in values):
        raise ValueError(f'{field} 需要有效的名称数组')
    if len(set(values)) != len(values):
        raise ValueError(f'{field} 含重复名称')
    return values


def vectors(data, field):
    if not isinstance(data, dict):
        raise ValueError(f'{field} 需要命名向量')
    for name, xyz in data.items():
        if not isinstance(xyz, list) or len(xyz) != 3 or not all(
                type(x) in (int, float) and abs(x) < 3.4e38 for x in xyz):
            raise ValueError(f'{field}.{name} 需要三个有限的浮点数')
    return data


@dataclass
class Model:
    symbol: str
    source: Path
    slots: list[str]
    anchors: dict[str, list[float]]
    colors: dict[str, list[float]]
    shaders: list[Path]


class Assets:
    def __init__(self, scene):
        scene = scene.resolve()
        self.root = scene.parents[1]
        self.models = {}
        self.files = set()
        declaration = scene / 'models.json'
        if not declaration.exists() and not declaration.is_symlink():
            return
        try:
            self.files.add(relative(scene, 'models.json'))
            self.visit_all(read_json(declaration), ())
        except (OSError, ValueError) as exc:
            raise ValueError(f'{declaration}: {exc}') from exc

    def visit_all(self, keys, stack):
        part = r'[a-z][a-z0-9]*(?:-[a-z0-9]+)*'
        for key in strings(keys, '模型列表', f'{part}/{part}'):
            if key in stack:
                raise ValueError('模型循环引用 ' + ' -> '.join((*stack, key)))
            if key in self.models:
                continue
            try:
                self.models[key] = self.visit(key, (*stack, key))
            except (OSError, ValueError) as exc:
                raise ValueError(f'{key}: {exc}') from exc

    def visit(self, key, stack):
        folder = relative(self.root / 'models', key)

        def file(name, suffix=None):
            path = relative(folder, name)
            if not path.is_file():
                raise ValueError(f'缺少资源 {path}')
            if suffix and path.suffix != suffix:
                raise ValueError(f'{name} 需要 {suffix} 文件')
            self.files.add(path)
            return path

        data = read_json(file('model.json'))
        if not isinstance(data, dict) or data.get('id') != key.split('/')[1]:
            raise ValueError('model.json 的 id 必须与目录同名')
        extra = set(data) - {'id', 'version', 'unit', 'up', 'forward', 'source', 'files',
                             'materials', 'slots', 'anchors', 'dependencies'}
        if extra:
            raise ValueError(f'model.json 未知字段 {sorted(extra)}')
        if type(data.get('version')) is not int or data['version'] < 1 or (
                data.get('unit'), data.get('up'), data.get('forward')) != ('meter', '+Y', '-Z'):
            raise ValueError('需要正整数版本号和 meter、+Y、-Z 坐标约定')
        self.visit_all(data.get('dependencies', []), stack)
        symbol = data['id'].replace('-', '_')
        if symbol in CPP_KEYWORDS or symbol == 'shader':
            raise ValueError(f'模型 id 与保留名称冲突 {symbol}')
        if any(model.symbol == symbol for model in self.models.values()):
            raise ValueError(f'重复模型 id {data["id"]}')
        source = file(data.get('source'), '.hpp')
        for name in strings(data.get('files', []), 'files'):
            file(name)
        anchors = vectors(data.get('anchors', {}), 'anchors')
        slots = strings(data.get('slots', []), 'slots')
        assigned, colors, shaders = [], {}, []
        for name in strings(data.get('materials', []), 'materials'):
            material = read_json(file(name, '.json'))
            if not isinstance(material, dict) or set(material) - {'slots', 'colors', 'shader', 'textures'}:
                raise ValueError(f'{name} 需要有效的材质定义')
            assigned.extend(strings(material.get('slots', []), name))
            for color, rgb in vectors(material.get('colors', {}), name).items():
                if color in colors:
                    raise ValueError(f'{name} 重复配色 {color}')
                colors[color] = rgb
            if 'shader' in material:
                shader = file(material['shader'], '.wgsl')
                if shader not in shaders:
                    shaders.append(shader)
            for texture in strings(material.get('textures', []), name):
                file(texture)
        if sorted(assigned) != sorted(slots):
            raise ValueError('材质槽与模型声明不匹配')
        strings([*slots, *anchors, *colors], '材质槽、锚点和配色', r'[A-Za-z][A-Za-z0-9]*')
        reserved = (CPP_KEYWORDS | {'Paint'}).intersection([*slots, *anchors])
        if reserved:
            raise ValueError(f'材质槽或锚点与保留名称冲突 {sorted(reserved)}')
        return Model(symbol, source, slots, anchors, colors, shaders)

    def generate(self, output):
        lines = ['#pragma once', '#include "gpu.hpp"', '#include "vec.hpp"']
        shader = ['namespace windfilm::assets {', 'inline ::std::string shader() {', '    ::std::string source;']
        for model in self.models.values():
            lines.append(f'namespace windfilm::assets::{model.symbol} {{')
            if model.slots:
                lines.append('enum Paint { ' + ', '.join(model.slots) + ' };')
            wgsl = [f'const {model.symbol}_{name}: i32 = {i};' for i, name in enumerate(model.slots)]
            for name, xyz in {**model.anchors, **model.colors}.items():
                coords = [str(float(x)) for x in xyz]
                wgsl.append(f'const {model.symbol}_{name} = vec3f({",".join(coords)});')
                if name in model.anchors:
                    values = ','.join(x + 'f' for x in coords)
                    lines.append(f'inline constexpr ::windfilm::Vec3 {name}{{{values}}};')
            lines.append('}')
            lines.append('#include "' + model.source.relative_to(self.root / 'models').as_posix() + '"')
            if wgsl:
                shader.append('    source += ' + json.dumps('\n'.join(wgsl) + '\n') + ';')
            for path in model.shaders:
                shader.append('    source += ::windfilm::loadText("' + path.relative_to(self.root).as_posix() + '");')
        shader.extend(['    return source;', '}', '}'])
        output.mkdir(parents=True, exist_ok=True)
        write_changed(output / 'windfilm_assets.hpp', ('\n'.join(lines + shader) + '\n').encode('utf8'))


def write_changed(path, data):
    if path.exists() and path.read_bytes() == data:
        return
    output = NamedTemporaryFile(dir=path.parent, delete=False)
    temp = Path(output.name)
    try:
        with output:
            output.write(data)
        temp.replace(path)
    finally:
        temp.unlink(missing_ok=True)


if __name__ == '__main__':
    try:
        Assets(Path(sys.argv[1])).generate(Path(sys.argv[2]))
    except (ValueError, OSError) as exc:
        sys.exit(str(exc))
