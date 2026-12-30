"""Rutas y nombre de Mosaiku. El nombre se cambia aquí y en ningún otro sitio."""
import os

NAME = "mosaiku"
TITLE = "Mosaiku"
REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = ("GoogleSansFlex.ttf", "Rubik.ttf", "PlusJakartaSans.ttf", "KronaOne.ttf")     # la de cada material; Krona One, para los títulos de «brutal»


class Paths:
    """Rutas a partir de un HOME y una raíz: las pruebas usan otras."""

    def __init__(self, home=None, root=None):
        self.home = home or os.path.expanduser("~")
        self.root = root or os.environ.get("MOSAIKU_ROOT", "")      # "" = el sistema real
        self.xdg = f"{self.home}/.config"
        self.conf = f"{self.xdg}/{NAME}"
        self.data = f"{self.home}/.local/share/{NAME}"
        self.app = f"{self.data}/app"
        self.installs = f"{self.data}/installs"
        self.state = f"{self.home}/.local/state/{NAME}"
        self.cache = f"{self.home}/.cache/{NAME}"
        self.bin = f"{self.home}/.local/bin"
        self.settings = f"{self.conf}/settings.json"
        self.colors = f"{self.state}/colors.json"
        self.hypr = f"{self.xdg}/hypr"
        self.pictures = f"{self.home}/Pictures"
        self.walls = f"{self.data}/wallpapers"

    def sys(self, path):
        """una ruta del sistema (/etc/...), dentro de la raíz de pruebas si la hay"""
        return self.root + path
