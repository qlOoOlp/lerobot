#!/usr/bin/env python

from dataclasses import dataclass

from ..config import TeleoperatorConfig


@TeleoperatorConfig.register_subclass("piper_leader")
@dataclass
class PiperLeaderConfig(TeleoperatorConfig):
    # Port to connect to the arm
    port: str

    # 구버전 필드 유지 (아직 구현에서 사용 안 함)
    # gripper를 열어둔 상태로 쓰는 토크 모드 구성에 쓰려던 값
    gripper_open_pos: float = 50.0
    # Leader arm can run in read-only mode when torque enable is not desired.
    require_torque: bool = False
    # Re-apply master mode at connect time to avoid stale role settings.
    auto_set_master: bool = True
    # Use control target (legacy behavior) or measured state for teleop action source.
    action_source: str = "control"

    def __post_init__(self) -> None:
        self.action_source = str(self.action_source).strip().lower()
        if self.action_source not in {"control", "state"}:
            raise ValueError(
                f"Invalid action_source={self.action_source!r}. Expected one of: 'control', 'state'."
            )
