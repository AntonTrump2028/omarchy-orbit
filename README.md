# Orbit • Шмули для Omarchy

Orbit — кастомная верхняя панель Omarchy с раскрывающимся «островом»: часы, рабочие столы,
медиауправление, тексты песен и быстрый доступ к приложениям. В комплекте также находится
необязательный локальный голосовой помощник Шмули, работающий через Ollama.

![Закрытый Orbit](preview/closed.png)
![Открытый Orbit](preview/open.png)
![Карточка Orbit](preview/card.png)

## Возможности

- полноэкранная верхняя панель на базе нативного Omarchy bar;
- раскрывающийся остров с часами и карточкой медиаплеера;
- MPRIS: play/pause, следующий/предыдущий трек и перемотка;
- тексты песен через LRCLIB только по нажатию кнопки;
- русский, украинский и английский интерфейс острова;
- необязательный голосовой/текстовый помощник с локальным Ollama;
- настраиваемые имя помощника, wake words и модель;
- резервное копирование конфигурации при установке.

## Требования

- Omarchy 4.x / Arch Linux, Hyprland и Omarchy Shell;
- Python 3.11+;
- для помощника: Ollama, модель Qwen и локальный микрофон;
- для текстов песен нужен интернет, запрос отправляется только после нажатия LRCLIB.

## Установка

```bash
git clone https://github.com/USER/omarchy-orbit.git
cd omarchy-orbit
python3 install.py
```

Установщик сохраняет резервные копии в `~/.config/omarchy/backups/`, устанавливает Orbit в
`~/.config/omarchy/plugins/kharabar.orbit`, регистрирует горячие клавиши и создаёт пользовательскую
службу Ollama. Перезагрузка не нужна:

```bash
omarchy-shell shell reloadPlugins
```

## Настройка имени и команд

```bash
mkdir -p ~/.config/shmuli
cp config.example.json ~/.config/shmuli/config.json
${EDITOR:-nano} ~/.config/shmuli/config.json
```

```json
{
  "assistant_name": "Орбита",
  "wake_words": ["орбита", "эй орбита"],
  "model": "qwen3:4b"
}
```

Команды и приложения редактируются в начале `assistant.py` в словарях `SITES`, `APPS` и `INFO`.
Используйте массивы аргументов, а не shell-строки:

```python
APPS["редактор"] = ["nvim"]
SITES["документы"] = "docs.example.org"
INFO["температура"] = ["sensors"]
```

## Команды

- `Super+Alt+H` — текстовый диалог;
- `Super+H` — включить/выключить голосовую службу;
- «Открой браузер», «Открой YouTube», «Запусти терминал»;
- «Пауза», «Продолжи», «Следующий трек», «Громче», «Тише»;
- «Память», «Диск», «Нагрузка»;
- «Кодекс, ...» — передать задачу в Codex.

```bash
ollama list
ollama run qwen3:4b
```

## Проверка

```bash
tmpdir=$(mktemp -d)
python3 orbit_install.py --build "$tmpdir/kharabar.orbit"
omarchy plugin validate "$tmpdir/kharabar.orbit"
rm -rf "$tmpdir"
omarchy plugin validate ~/.config/omarchy/plugins/kharabar.orbit
omarchy agent look plugin ~/.config/omarchy/plugins/kharabar.orbit
```

## Безопасность

Плагин работает внутри несandbox-ированного процесса Omarchy Shell. Голосовой помощник может
передавать локальной модели инструмент `terminal`, выполняющий Bash от имени пользователя.
Проверяйте команды, затрагивающие `sudo`, удаление файлов, сеть или отправку сообщений.
Подробности — в [SECURITY.md](SECURITY.md).

Не включайте в GitHub-архив `speech-cache/`, `__pycache__/`, `.bak` и личные конфиги.

## Структура

```text
orbit/              QML-плагин и локализации
orbit_install.py    сборка из текущего Omarchy Bar.qml
install.py          установка Orbit и интеграций помощника
assistant.py        текстовый/голосовой помощник
speech.py           локальная озвучка
config.example.json пример настроек
SECURITY.md         модель угроз и ограничения
preview/            скриншоты для README
```

## Лицензия

Добавьте лицензию перед публикацией. Код Orbit использует интерфейсы Omarchy и должен сохранять
уведомление об исходном проекте Omarchy, если это требуется его лицензией.
