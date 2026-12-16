"""Local Russian speech with cached replies."""
import hashlib
import os
import random
import subprocess
import tempfile
from pathlib import Path

ASSETS = Path.home() / ".local/share/jarvis"
CACHE = Path(__file__).parent / "speech-cache"
PHRASES = {
    "done": ("Хорошо, сэр.", "Готово, сэр.", "Выполнено."),
    "open": ("Уже открываю, сэр.", "Открываю.", "Хорошо, сэр."),
    "search": ("Ищу, сэр.", "Сейчас найду."),
    "wake": ("Слушаю, сэр.", "Да, сэр?"),
    "codex": ("Передал задачу в Кодекс, сэр.",),
    "error": ("Не получилось, сэр. Проверьте сообщение об ошибке.",),
    "sleep": ("Хорошо, сэр. Отключаю прослушивание.",),
    "server": ("Сервер выключен, сэр.",),
}
last = {}


def phrase(kind):
    choices = PHRASES[kind]
    alternatives = [text for text in choices if text != last.get(kind)]
    last[kind] = random.choice(alternatives or choices)
    return last[kind]


def synthesize(text):
    CACHE.mkdir(exist_ok=True)
    target = CACHE / (hashlib.sha256(text.encode()).hexdigest() + ".wav")
    if target.exists():
        return target
    fd, temporary = tempfile.mkstemp(suffix=".wav", dir=CACHE)
    os.close(fd)
    try:
        command = [str(ASSETS / "piper/piper"), "--model", str(ASSETS / "models/ru_RU-ruslan-medium.onnx"),
                   "--output_file", temporary, "--espeak_data", str(ASSETS / "piper/espeak-ng-data")]
        try:
            subprocess.run(command, input=text + "\n", text=True, capture_output=True, timeout=20, check=True)
        except (OSError, subprocess.SubprocessError):
            subprocess.run(["espeak-ng", "-v", "ru", "-w", temporary, "--", text],
                           capture_output=True, timeout=10, check=True)
        os.replace(temporary, target)
        return target
    finally:
        Path(temporary).unlink(missing_ok=True)


def speak(text):
    print("Ответ:", text, flush=True)
    subprocess.run(["pw-play", str(synthesize(text[:1500]))], timeout=120, check=True)


if __name__ == "__main__":
    for options in PHRASES.values():
        for text in options:
            print(synthesize(text), flush=True)
