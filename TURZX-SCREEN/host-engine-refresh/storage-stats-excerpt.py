# Separate verbatim excerpts from ~/Documents/dashboard/stats.py, checked 2026-10-08.
# Imports, classes, and surrounding methods omitted; this is not a runnable module.
STORAGE_VOLUMES: tuple[tuple[str, Path, str], ...] = (
    ("SSD", Path("/"), "ssd"),
    ("NVMe", Path("/mnt/nvme"), "nvme"),
    ("GAMES", Path("/mnt/games"), "games"),
)

    ssd: VolumeStats = field(default_factory=VolumeStats)
    nvme: VolumeStats = field(default_factory=VolumeStats)
    games: VolumeStats = field(default_factory=VolumeStats)

    def _is_exact_mount(mount: Path) -> bool:
        """True only if path is its own mountpoint, not a dir on a parent FS."""
        try:
            if not mount.exists():
                return False
            return mount.is_mount()
        except OSError:
            return False

    @staticmethod
    def _read_volume_usage(label: str, mount: Path, name: str) -> VolumeStats:
        # Skip dirs that exist on a parent FS (would report the wrong disk).
        if not StatsCollector._is_exact_mount(mount):
            return VolumeStats(label=label, name=name, mounted=False)
        try:
            usage = psutil.disk_usage(str(mount))
        except (OSError, PermissionError):
            return VolumeStats(label=label, name=name, mounted=False)
        return VolumeStats(
            label=label,
            name=name,
            percent=usage.percent,
            used_gb=usage.used / (1024**3),
            total_gb=usage.total / (1024**3),
            mounted=True,
        )

    def close(self) -> None:
        self._bonsai.close()

            ssd=self._read_volume_usage("SSD", STORAGE_VOLUMES[0][1], self._volume_names.get("ssd", "SSD")),
            nvme=self._read_volume_usage("NVMe", STORAGE_VOLUMES[1][1], self._volume_names.get("nvme", "NVMe")),
            games=self._read_volume_usage("GAMES", STORAGE_VOLUMES[2][1], self._volume_names.get("games", "GAMES")),
