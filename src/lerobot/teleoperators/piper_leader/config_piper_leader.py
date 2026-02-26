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
