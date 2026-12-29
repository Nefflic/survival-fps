#!/usr/bin/env python3
import os, re, shutil, pathlib, sys

if not os.path.exists('project.godot'):
    sys.exit('Запусти из папки проекта (где лежит project.godot)')

def detect(src):
    return '\t' if '\n\t' in src else '    '

def fix(code, ind):
    return re.sub(r'(?m)^((?:    )+)', lambda m: ind * (len(m.group(1)) // 4), code)

report = []

# ---------- 1. статистика справа и переключатель ----------
tp = pathlib.Path('game/debug/test_mode.gd')
ts = tp.read_text()
if 'weapon_hud_visible' in ts:
    report.append('статистика: уже переделана, пропускаю')
else:
    shutil.copy(tp, str(tp) + '.bak_stats1')
    ind = detect(ts)
    def need(pattern, label):
        rx = re.compile(pattern)
        if len(rx.findall(ts)) != 1:
            sys.exit('Не нашёл место: ' + label)
        return rx

    rx = need(r'(?m)^([ \t]*)add_toggle\(box, "hit", [^\n]*\n', 'переключатель хитбоксов')
    ts = rx.sub(lambda m: m.group(0) + m.group(1) + 'add_toggle(box, "stats", "Статистика оружия справа", func(on: bool) -> void: set_stats_visible(on))\n', ts)

    rx = need(r'(?m)^([ \t]*)set_check\("hit", hitboxes_on\)\n', 'синхронизация галочек')
    ts = rx.sub(lambda m: m.group(0) + m.group(1) + 'set_check("stats", weapon_hud_visible)\n', ts)

    rx = need(r'(?m)^([ \t]*)weapon_hud\.position = Vector2\(20\.0, 500\.0\)\n', 'позиция блока статистики')
    def place(m):
        i = m.group(1)
        lines = [
            'weapon_hud.set_anchors_preset(Control.PRESET_CENTER_RIGHT)',
            'weapon_hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN',
            'weapon_hud.offset_left = -640.0',
            'weapon_hud.offset_right = -20.0',
            'weapon_hud.offset_top = -60.0',
            'weapon_hud.offset_bottom = 60.0',
            'weapon_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT',
        ]
        return ''.join(i + l + '\n' for l in lines)
    ts = rx.sub(place, ts)

    rx = need(r'(?m)^func update_weapon_hud\(\) -> void:\n', 'функция update_weapon_hud')
    def head(m):
        return (m.group(0)
            + ind + 'if not weapon_hud_visible:\n'
            + ind + ind + 'if weapon_hud != null:\n'
            + ind + ind + ind + 'weapon_hud.visible = false\n'
            + ind + ind + 'return\n'
            + ind + 'if weapon_hud != null:\n'
            + ind + ind + 'weapon_hud.visible = true\n')
    ts = rx.sub(head, ts)

    ts = ts.rstrip() + '\n' + fix("""

var weapon_hud_visible: bool = true


func set_stats_visible(on: bool) -> void:
    weapon_hud_visible = on
""", ind)
    tp.write_text(ts)
    report.append('статистика: перенесена вправо, переключатель добавлен в панель T')

# ---------- 2. модели из меток ----------
WANT = {
    'ak74': 'q-guns50-assaultrifle-2',
    'awm': 'q-guns50-sniperrifle-3',
    'revolver': 'q-guns50-revolver-1',
    'uzi': 'k-weapon-uzilong',
    'glock': 'k-weapon-pistol',
    'm4a1': 'q-guns50-assaultrifle2-1',
    'ump': 'q-guns50-submachinegun-2',
}
mp = pathlib.Path('weapons/core/weapon_models.gd')
if not mp.exists():
    sys.exit('Нет weapons/core/weapon_models.gd: сначала патч с загрузчиком моделей')
ms = mp.read_text()
missing = [k for k in WANT if not re.search(r'(?m)^\s*"%s":\s*\{' % k, ms)]
if missing:
    shutil.copy(mp, str(mp) + '.bak_models3')
    mind = detect(ms)
    anchor = 'const MODELS := {\n'
    if ms.count(anchor) != 1:
        sys.exit('Не нашёл const MODELS в weapon_models.gd')
    add = ''.join(mind + '"%s": {"scene": "%s"},\n' % (k, WANT[k]) for k in missing)
    ms = ms.replace(anchor, anchor + add)
    mp.write_text(ms)
    report.append('модели: добавлены ' + ', '.join(missing))
else:
    report.append('модели: все 7 меток уже подключены')
lost = [v for v in WANT.values() if not pathlib.Path('weapons/models/%s.glb' % v).exists()]
if lost:
    report.append('ВНИМАНИЕ, нет файлов моделей: ' + ', '.join(lost))

print('\n'.join(report))
