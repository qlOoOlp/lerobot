#!/usr/bin/env python

import logging
import time
from pathlib import Path
from typing import Any

from lerobot.motors import Motor, MotorCalibration, MotorNormMode
from lerobot.motors.piper import PiperMotorsBus
from lerobot.processor import RobotAction
from lerobot.utils.decorators import check_if_already_connected, check_if_not_connected

from ..teleoperator import Teleoperator
from .config_piper_leader import PiperLeaderConfig

logger = logging.getLogger(__name__)


class PiperLeader(Teleoperator):
    config_class = PiperLeaderConfig
    name = "piper_leader"

    def __init__(self, config: PiperLeaderConfig):
        super().__init__(config)
        self.config = config
        self.id = config.id
        self.port = config.port

        # 구버전 하드코딩 calibration 그대로 유지
        self.bus = PiperMotorsBus(
            id=config.id,
            port=config.port,
            motors={
                "joint1": Motor(1, "AGILEX-M", MotorNormMode.RANGE_M100_100),
                "joint2": Motor(2, "AGILEX-M", MotorNormMode.RANGE_M100_100),
                "joint3": Motor(3, "AGILEX-M", MotorNormMode.RANGE_M100_100),
                "joint4": Motor(4, "AGILEX-S", MotorNormMode.RANGE_M100_100),
                "joint5": Motor(5, "AGILEX-S", MotorNormMode.RANGE_M100_100),
                "joint6": Motor(6, "AGILEX-S", MotorNormMode.RANGE_M100_100),
                "gripper": Motor(7, "AGILEX-S", MotorNormMode.RANGE_0_100),
            },
            calibration={
                "joint1": MotorCalibration(1, 0, 0, -150000, 150000),
                "joint2": MotorCalibration(2, 0, 0, 0, 180000),
                "joint3": MotorCalibration(3, 0, 0, -170000, 0),
                "joint4": MotorCalibration(4, 0, 0, -100000, 100000),
                "joint5": MotorCalibration(5, 0, 0, -65000, 65000),
                "joint6": MotorCalibration(6, 0, 0, -100000, 130000),
                "gripper": MotorCalibration(7, 0, 0, 0, 68000),
            },
        )

    def __str__(self) -> str:
        return f"{self.id} {self.__class__.__name__}"

    @property
    def action_features(self) -> dict[str, type]:
        return {f"{motor}.pos": float for motor in self.bus.motors}

    @property
    def feedback_features(self) -> dict[str, type]:
        return {}

    @property
    def is_connected(self) -> bool:
        return self.bus.is_connected

    # 신버전 파이프라인에서는 connect 실패를 무한 재시도 대신 예외로 올리는 편이 안전함.
    @check_if_already_connected
    def connect(self, calibrate: bool = True) -> None:
        _ = calibrate
        if not self.bus.connect():
            raise ConnectionError(f"{self} failed to connect bus on port {self.port!r}.")

        logger.info(f"{self} connected.")

        if self.config.auto_set_master:
            self.bus.set_master()
            logger.info(f"{self} set master mode.")

        if self.config.require_torque:
            torque_retry = 20
            while torque_retry and not self.bus.enable_torque():
                logger.info(f"{self} retry torque on.")
                torque_retry -= 1
                time.sleep(0.1)
            if torque_retry == 0:
                raise ConnectionError(f"{self} failed to enable torque.")

            logger.info(f"{self} torque on.")
        else:
            logger.info(f"{self} skip torque enable (read-only leader mode).")

    @property
    def is_calibrated(self) -> bool:
        return True

    # 구버전 구조 유지: 일단 미구현
    def calibrate(self) -> None:
        pass

    # 구버전 구조 유지: 일단 미구현 (하드코딩 calibration 사용)
    def _load_calibration(self, fpath: Path | None = None) -> None:
        pass

    def _save_calibration(self, fpath: Path | None = None) -> None:
        pass

    def configure(self) -> None:
        pass

    def setup_motors(self) -> None:
        if not self.bus.connect():
            raise ConnectionError(f"{self} failed to connect bus for setup_motors().")
        self.bus.set_master()

    # 신버전 계약에 맞게 `.pos` 키로 반환 (구버전은 여기 불일치였음)
    @check_if_not_connected
    def get_action(self) -> RobotAction:
        if self.config.action_source == "state":
            action = self.bus.get_action()
        else:
            action = self.bus.get_control()
        return {f"{motor}.pos": val for motor, val in action.items()}

    # 구버전 helper 유지 (필수 메서드는 아님)
    def is_protected(self) -> bool:
        return False

    # 구버전 구조 유지: 미구현
    def send_feedback(self, feedback: dict[str, Any]) -> None:
        pass

    def disconnect(self) -> None:
        if self.bus.is_connected:
            self.bus.disable_torque()
            self.bus.disconnect()
