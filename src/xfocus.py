import asyncio
from datetime import date
import json
from pathlib import Path
import threading
import customtkinter as ctk
from desktop_notifier import DesktopNotifier, Icon
from PIL import Image, ImageTk, UnidentifiedImageError
import pygame

# --- Paths & Storage ---
APP_DIR = Path(__file__).resolve().parent
STATE_PATH = APP_DIR / "jsons" / "timer_state.json"
ALARM_PATH = APP_DIR / "sound" / "alarm.mp3"
ICON_PATH = APP_DIR / "assets" / "XFocusLogo.png"
STATE_PATH.parent.mkdir(parents=True, exist_ok=True)

notifier = DesktopNotifier(
    app_name="XFocus",
    app_icon=Icon(path=ICON_PATH) if ICON_PATH.exists() else None,
)


def send_notification(title: str, message: str) -> None:
    def _runner():
        async def _send():
            try:
                await notifier.send(title=title, message=message)
            except Exception as exc:
                print(f"[Notify warning] {exc}")

        asyncio.run(_send())

    threading.Thread(target=_runner, daemon=True).start()


DEFAULT_STATE = {
    "last_minutes": 25,
    "today": str(date.today()),
    "today_seconds": 0,
    "sessions": 0,
    "theme": "Dark",
}


def load_state() -> dict:
    if STATE_PATH.exists():
        try:
            with open(STATE_PATH, "r", encoding="utf-8") as f:
                data = {**DEFAULT_STATE, **json.load(f)}
            if data["today"] != str(date.today()):
                data["today"] = str(date.today())
                data["today_seconds"] = 0
            return data
        except (json.JSONDecodeError, OSError):
            pass
    return dict(DEFAULT_STATE)


def save_state(state: dict) -> None:
    with open(STATE_PATH, "w", encoding="utf-8") as f:
        json.dump(state, f, indent=4)


class XFocusApp(ctk.CTk):
    def __init__(self):
        super().__init__()
        # Use app_state instead of self.state so CustomTkinter's window.state() isn't shadowed
        self.app_state = load_state()
        ctk.set_appearance_mode(self.app_state["theme"])

        self.title("XFocus")
        self.geometry("360x400")
        self.resizable(False, False)

        if ICON_PATH.exists():
            try:
                with Image.open(ICON_PATH) as img:
                    self.icon = ImageTk.PhotoImage(img.convert("RGBA"))
                self.iconphoto(True, self.icon)
            except (OSError, UnidentifiedImageError) as exc:
                print(f"[Icon warning] Could not load {ICON_PATH}: {exc}")

        pygame.mixer.init()
        self.alarm = pygame.mixer.Sound(str(ALARM_PATH)) if ALARM_PATH.exists() else None
        self.alarm_playing = False

        self.after_id = None
        self.mode = "Focus"
        self.remaining_seconds = int(self.app_state["last_minutes"]) * 60
        self.running = False
        self.paused = False

        self._build_ui()
        self._refresh_stats()
        self._render_clock()
        self.protocol("WM_DELETE_WINDOW", self.on_close)

    def _build_ui(self):
        top = ctk.CTkFrame(self, fg_color="transparent")
        top.pack(fill="x", padx=18, pady=(14, 6))

        self.mode_lbl = ctk.CTkLabel(top, text="FOCUS", font=("Arial", 13, "bold"))
        self.mode_lbl.pack(side="left")

        ctk.CTkButton(top, text="Theme", width=68, command=self.toggle_theme).pack(side="right")

        self.subject_entry = ctk.CTkEntry(self, placeholder_text="What are you studying? (optional)", width=300)
        self.subject_entry.pack(pady=(6, 10))

        presets = ctk.CTkFrame(self, fg_color="transparent")
        presets.pack(pady=(0, 8))
        for label, mins, mode in [("25m Focus", 25, "Focus"), ("5m Break", 5, "Break"), ("50m Deep", 50, "Focus")]:
            ctk.CTkButton(
                presets,
                text=label,
                width=92,
                command=lambda m=mins, md=mode: self.set_preset(m, md),
            ).pack(side="left", padx=4)

        custom = ctk.CTkFrame(self, fg_color="transparent")
        custom.pack(pady=(4, 6))
        ctk.CTkLabel(custom, text="Minutes:").pack(side="left", padx=(0, 6))
        self.mins_entry = ctk.CTkEntry(custom, width=70, justify="center")
        self.mins_entry.insert(0, str(self.app_state["last_minutes"]))
        self.mins_entry.pack(side="left")

        self.clock_lbl = ctk.CTkLabel(self, text="25:00", font=("Arial", 54, "bold"))
        self.clock_lbl.pack(pady=(12, 14))

        controls = ctk.CTkFrame(self, fg_color="transparent")
        controls.pack(pady=(0, 14))

        self.start_btn = ctk.CTkButton(controls, text="Start", width=95, command=self.start)
        self.start_btn.pack(side="left", padx=4)

        self.pause_btn = ctk.CTkButton(controls, text="Pause", width=95, command=self.toggle_pause)
        self.pause_btn.pack(side="left", padx=4)

        self.stop_btn = ctk.CTkButton(
            controls, text="Reset", width=95, fg_color="#b91c1c", hover_color="#991b1b", command=self.reset
        )
        self.stop_btn.pack(side="left", padx=4)

        self.stats_lbl = ctk.CTkLabel(self, text="", font=("Arial", 12))
        self.stats_lbl.pack(pady=(6, 0))

    def set_preset(self, minutes: int, mode: str):
        self._cancel_after()
        self._stop_alarm()
        self.running = False
        self.paused = False
        self.pause_btn.configure(text="Pause")
        self.mode = mode
        self.mode_lbl.configure(text=mode.upper())
        self.mins_entry.delete(0, "end")
        self.mins_entry.insert(0, str(minutes))
        self.remaining_seconds = minutes * 60
        self.app_state["last_minutes"] = minutes
        save_state(self.app_state)
        self._render_clock()

    def start(self):
        self._cancel_after()
        self._stop_alarm()

        try:
            minutes = float(self.mins_entry.get())
            if minutes <= 0:
                raise ValueError
        except ValueError:
            self.clock_lbl.configure(text="ERR")
            return

        self.app_state["last_minutes"] = minutes
        save_state(self.app_state)

        if not self.running or self.remaining_seconds <= 0:
            self.remaining_seconds = int(minutes * 60)

        self.running = True
        self.paused = False
        self.pause_btn.configure(text="Pause")
        self._tick()

    def toggle_pause(self):
        if self.alarm_playing:
            self._stop_alarm()
            return
        if not self.running:
            return

        if not self.paused:
            self._cancel_after()
            self.paused = True
            self.pause_btn.configure(text="Resume")
        else:
            self.paused = False
            self.pause_btn.configure(text="Pause")
            self._tick()

    def reset(self):
        self._cancel_after()
        self._stop_alarm()
        self.running = False
        self.paused = False
        self.pause_btn.configure(text="Pause")
        try:
            minutes = float(self.mins_entry.get())
        except ValueError:
            minutes = self.app_state["last_minutes"]
        self.remaining_seconds = max(1, int(minutes * 60))
        save_state(self.app_state)
        self._render_clock()

    def _tick(self):
        self._render_clock()
        if self.remaining_seconds > 0:
            self.remaining_seconds -= 1
            if self.mode == "Focus":
                self.app_state["today_seconds"] += 1
            self.after_id = self.after(1000, self._tick)
        else:
            self.running = False
            self.after_id = None
            if self.alarm is not None:
                self.alarm.play(loops=-1)
                self.alarm_playing = True
                self.pause_btn.configure(text="Stop Alarm")

            subject = self.subject_entry.get().strip()
            detail = f" ({subject})" if subject else ""
            if self.mode == "Focus":
                self.app_state["sessions"] += 1
                save_state(self.app_state)
                self._refresh_stats()
                send_notification(
                    "XFocus — Session Complete",
                    f"Focus session finished{detail}. Time for a break!",
                )
            else:
                send_notification(
                    "XFocus — Break Over",
                    f"Break finished{detail}. Ready to focus?",
                )

    def _render_clock(self):
        mins, secs = divmod(max(self.remaining_seconds, 0), 60)
        self.clock_lbl.configure(text=f"{mins:02d}:{secs:02d}")

    def _refresh_stats(self):
        mins_today = self.app_state["today_seconds"] // 60
        self.stats_lbl.configure(text=f"Today: {mins_today}m  •  Sessions: {self.app_state['sessions']}")

    def toggle_theme(self):
        next_mode = "Light" if ctk.get_appearance_mode() == "Dark" else "Dark"
        ctk.set_appearance_mode(next_mode)
        self.app_state["theme"] = next_mode
        save_state(self.app_state)

    def _cancel_after(self):
        if self.after_id is not None:
            self.after_cancel(self.after_id)
            self.after_id = None

    def _stop_alarm(self):
        if self.alarm is not None:
            self.alarm.stop()
        self.alarm_playing = False
        if not self.paused:
            self.pause_btn.configure(text="Pause")

    def on_close(self):
        self._cancel_after()
        self._stop_alarm()
        save_state(self.app_state)
        self.destroy()
        pygame.quit()


if __name__ == "__main__":
    XFocusApp().mainloop()
