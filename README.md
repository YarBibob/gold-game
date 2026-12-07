# Пошук золота

Міні adventure/strategy гра про пошук золота на Godot 4.7.2. Ти — менеджер: відправляєш робітників на ділянки, читаєш карти, наймаєш бригаду, конкуруєш із суперниками й будуєш маєток.

**Грати онлайн:** https://yarbibob.github.io/gold-game/docs/gold/

**Усі міні-ігри:** https://yarbibob.github.io/gold-game/

## Структура
- `scripts/`, `scenes/`, `data/` — код і дані гри (відкривається в Godot 4.7.2)
- `tests/` — headless-тести (`Godot --headless -s tests/test_sim.gd --path .`)
- `docs/` — сайт міні-ігор для GitHub Pages: `docs/index.html` — каталог, `docs/gold/` — веб-збірка цієї гри

## Оновити сайт
1. У Godot: Project → Export → Web → експорт у `docs/gold/index.html` (вже налаштовано в пресеті)
2. Закомітити й запушити — GitHub Pages оновиться за хвилину-дві.
