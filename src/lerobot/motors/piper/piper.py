#!/usr/bin/env python

import logging
import time
from typing import Any

# 구버전 piper_sdk import 유지
from piper_sdk import C_PiperInterface_V2

# wego_piper 대신 로컬 이식본 사용
from .port_handler import PortHandler

# 신버전에서는 MotorsBus(=SerialMotorsBus)를 상속하면 안 됨 (CAN 기반이라 안 맞음)
from ..motors_bus import Motor, MotorCalibration, MotorNormMode, MotorsBusBase, Value
from .tables import (
    INITIALIZE_POSITION,
    MODEL_BAUDRATE_TABLE,
    MODEL_CONTROL_TABLE,
    MODEL_ENCODING_TABLE,
    MODEL_NUMBER_TABLE,
    MODEL_RESOLUTION_TABLE,
)

logger = logging.getLogger(__name__)


class PiperMotorsBus(MotorsBusBase):
    available_baudrates = [500_000, 1_000_000]
    default_timeout = 1000
    model_baudrate_table = MODEL_BAUDRATE_TABLE
    model_ctrl_table = MODEL_CONTROL_TABLE
    model_encoding_table = MODEL_ENCODING_TABLE
    model_number_table = MODEL_NUMBER_TABLE
    model_resolution_table = MODEL_RESOLUTION_TABLE
    normalized_data = ["Present_Position", "Goal_Position"]
    apply_drive_mode = False

    def __init__(
        self,
        id: str,
        port: str,
        motors: dict[str, Motor],
        calibration: dict[str, MotorCalibration] | None = None,
    ):
        super().__init__(port, motors, calibration)

        self.port_handler = PortHandler()
        self.id = id
        self.piper = C_PiperInterface_V2(port)

        # 신버전 호환용 최소 헬퍼
        self._id_to_name_dict = {m.id: name for name, m in self.motors.items()}
        self._id_to_model_dict = {m.id: m.model for m in self.motors.values()}

        logger.info(f"{id} : {port} is selected.")

    # 신버전 MotorsBusBase 필수
    @property
    def is_connected(self) -> bool:
        return self.port_handler.is_open

    # 구버전 동작 유지 (bool 반환)
    def connect(self, handshake: bool = True) -> bool:
        _ = handshake
        self.port_handler.setupPort(self.piper)
        return self.port_handler.openPort()

    def clear_gripper(self):
        self.piper.GripperCtrl(0, 1000, 0x03, 0)

    def parking(self):
        timeout = 100  # 10 sec
        self.set_action(INITIALIZE_POSITION, False)
        time.sleep(0.1)
        status = self.piper.GetArmStatus()

        while status.arm_status.motion_status and timeout:
            self.set_action(INITIALIZE_POSITION, False)
            time.sleep(0.1)
            status = self.piper.GetArmStatus()
            timeout -= 1

    def disconnect(self, disable_torque: bool = False) -> None:
        if disable_torque:
            self.parking()
            self.piper.DisablePiper()

        self.port_handler.closePort()

    # 신버전 MotorsBusBase 필수
    def write_calibration(self, calibration_dict: dict[str, MotorCalibration], cache: bool = True) -> None:
        if cache:
            self.calibration = calibration_dict

    def disable_torque(self, motors: int | str | list[str] | None = None, num_retry: int = 0) -> None:
        # 구버전 동작 유지: motors 인자는 현재 무시하고 전체 disable
        while self.piper.DisablePiper() and num_retry:
            num_retry -= 1
            time.sleep(0.01)

    # 구버전 helper 유지
    def _disable_torque(self, motor, model=None, num_retry=0):
        _ = model
        while self.piper.DisableArm(motor) and num_retry:
            num_retry -= 1
            time.sleep(0.01)

    def _id_to_model(self, motor):
        if isinstance(motor, str):
            return self.motors[motor].model
        return self._id_to_model_dict[motor]

    def _id_to_name(self, motor_id: int):
        return self._id_to_name_dict[motor_id]

    def _normalize(self, ids_values: dict[str, int | float]) -> dict[str, float]:
        if not self.calibration:
            raise RuntimeError(f"{self} has no calibration registered.")

        normalized_values = {}
        for id_, val in ids_values.items():
            # 구버전은 실제로 motor name(str) 키를 넘기므로 그대로 유지
            motor = id_
            min_ = self.calibration[motor].range_min
            max_ = self.calibration[motor].range_max
            drive_mode = self.apply_drive_mode and self.calibration[motor].drive_mode
            if max_ == min_:
                raise ValueError(f"Invalid calibration for motor '{motor}': min and max are equal.")

            bounded_val = min(max_, max(min_, val))
            if self.motors[motor].norm_mode is MotorNormMode.RANGE_M100_100:
                norm = (((bounded_val - min_) / (max_ - min_)) * 200) - 100
                normalized_values[id_] = -norm if drive_mode else norm
            elif self.motors[motor].norm_mode is MotorNormMode.RANGE_0_100:
                norm = ((bounded_val - min_) / (max_ - min_)) * 100
                normalized_values[id_] = 100 - norm if drive_mode else norm
            elif self.motors[motor].norm_mode is MotorNormMode.DEGREES:
                mid = (min_ + max_) / 2
                max_res = self.model_resolution_table[self._id_to_model(id_)] - 1
                normalized_values[id_] = (val - mid) * 360 / max_res
            else:
                raise NotImplementedError

        return normalized_values

    def _unnormalize(self, ids_values: dict[str, float]) -> dict[str, int]:
        if not self.calibration:
            raise RuntimeError(f"{self} has no calibration registered.")

        unnormalized_values = {}
        for id_, val in ids_values.items():
            motor = id_
            min_ = self.calibration[motor].range_min
            max_ = self.calibration[motor].range_max
            drive_mode = self.apply_drive_mode and self.calibration[motor].drive_mode
            if max_ == min_:
                raise ValueError(f"Invalid calibration for motor '{motor}': min and max are equal.")

            if self.motors[motor].norm_mode is MotorNormMode.RANGE_M100_100:
                val = -val if drive_mode else val
                bounded_val = min(100.0, max(-100.0, val))
                unnormalized_values[id_] = int(((bounded_val + 100) / 200) * (max_ - min_) + min_)
            elif self.motors[motor].norm_mode is MotorNormMode.RANGE_0_100:
                val = 100 - val if drive_mode else val
                bounded_val = min(100.0, max(0.0, val))
                unnormalized_values[id_] = int((bounded_val / 100) * (max_ - min_) + min_)
            elif self.motors[motor].norm_mode is MotorNormMode.DEGREES:
                mid = (min_ + max_) / 2
                max_res = self.model_resolution_table[self._id_to_model(id_)] - 1
                unnormalized_values[id_] = int((val * max_res / 360) + mid)
            else:
                raise NotImplementedError

        return unnormalized_values

    def enable_torque(self, motors: str | list[str] | None = None, num_retry: int = 0) -> bool:
        _ = motors
        retry = 10
        while (not self.piper.EnablePiper()) and retry:
            retry -= 1
            time.sleep(0.1)

        logger.info(f"{self.piper.GetArmEnableStatus()}")
        if not retry:
            return False

        logger.info(f"{self.id} torque on.")
        return True

    def get_action(self) -> dict[str, Any]:
        msg_joint = self.piper.GetArmJointMsgs()
        msg_gripr = self.piper.GetArmGripperMsgs()
        rlt = {
            "joint1": float(msg_joint.joint_state.joint_1),
            "joint2": float(msg_joint.joint_state.joint_2),
            "joint3": float(msg_joint.joint_state.joint_3),
            "joint4": float(msg_joint.joint_state.joint_4),
            "joint5": float(msg_joint.joint_state.joint_5),
            "joint6": float(msg_joint.joint_state.joint_6),
            "gripper": float(msg_gripr.gripper_state.grippers_angle),
        }
        return self._normalize(rlt)

    def get_control(self) -> dict[str, Any]:
        msg_joint = self.piper.GetArmJointCtrl()
        msg_gripr = self.piper.GetArmGripperCtrl()
        rlt = {
            "joint1": float(msg_joint.joint_ctrl.joint_1),
            "joint2": float(msg_joint.joint_ctrl.joint_2),
            "joint3": float(msg_joint.joint_ctrl.joint_3),
            "joint4": float(msg_joint.joint_ctrl.joint_4),
            "joint5": float(msg_joint.joint_ctrl.joint_5),
            "joint6": float(msg_joint.joint_ctrl.joint_6),
            "gripper": float(msg_gripr.gripper_ctrl.grippers_angle),
        }
        return self._normalize(rlt)

    def set_action(self, action: dict[str, Any], is_conv: bool = True) -> dict[str, Any]:
        if is_conv:
            action_denormalzed = self._unnormalize(action)
        else:
            action_denormalzed = action

        self.piper.ModeCtrl(0x01, 0x01, 30, 0x00)
        self.piper.JointCtrl(
            int(action_denormalzed["joint1"]),
            int(action_denormalzed["joint2"]),
            int(action_denormalzed["joint3"]),
            int(action_denormalzed["joint4"]),
            int(action_denormalzed["joint5"]),
            int(action_denormalzed["joint6"]),
        )
        self.piper.GripperCtrl(abs(int(action_denormalzed["gripper"])), 1000, 0x03, 0)
        return self.get_control()

    # 신버전 MotorsBusBase 필수 (최소 래퍼)
    def read(
        self,
        data_name: str,
        motor: str,
        *,
        normalize: bool = True,
        num_retry: int = 0,
    ) -> Value:
        _ = num_retry
        return self.sync_read(data_name, [motor], normalize=normalize)[motor]

    # 신버전 MotorsBusBase 필수 (최소 래퍼)
    def write(
        self,
        data_name: str,
        motor: str,
        value: Value,
        *,
        normalize: bool = True,
        num_retry: int = 0,
    ) -> None:
        _ = num_retry
        self.sync_write(data_name, {motor: value}, normalize=normalize)

    # 신버전 MotorsBusBase 필수 (최소 래퍼)
    def sync_read(
        self,
        data_name: str,
        motors: str | list[str] | None = None,
        *,
        normalize: bool = True,
        num_retry: int = 0,
    ) -> dict[str, Value]:
        _ = num_retry

        if data_name == "Present_Position":
            values = self.get_action() if normalize else self._read_present_raw()
        elif data_name == "Goal_Position":
            values = self.get_control() if normalize else self._read_goal_raw()
        else:
            raise NotImplementedError(
                f"PiperMotorsBus.sync_read only supports 'Present_Position'/'Goal_Position', got {data_name!r}"
            )

        if motors is None:
            return values
        if isinstance(motors, str):
            return {motors: values[motors]}
        return {m: values[m] for m in motors}

    # 신버전 MotorsBusBase 필수 (최소 래퍼)
    def sync_write(
        self,
        data_name: str,
        values: Value | dict[str, Value],
        *,
        normalize: bool = True,
        num_retry: int = 0,
    ) -> None:
        _ = num_retry

        if data_name != "Goal_Position":
            raise NotImplementedError(
                f"PiperMotorsBus.sync_write only supports 'Goal_Position', got {data_name!r}"
            )

        if isinstance(values, (int, float)):
            target = {motor: values for motor in self.motors}
        else:
            target = values

        self.set_action(target, is_conv=normalize)

    # raw helper (신버전 sync_read normalize=False 용)
    def _read_present_raw(self) -> dict[str, Any]:
        msg_joint = self.piper.GetArmJointMsgs()
        msg_gripr = self.piper.GetArmGripperMsgs()
        return {
            "joint1": float(msg_joint.joint_state.joint_1),
            "joint2": float(msg_joint.joint_state.joint_2),
            "joint3": float(msg_joint.joint_state.joint_3),
            "joint4": float(msg_joint.joint_state.joint_4),
            "joint5": float(msg_joint.joint_state.joint_5),
            "joint6": float(msg_joint.joint_state.joint_6),
            "gripper": float(msg_gripr.gripper_state.grippers_angle),
        }

    def _read_goal_raw(self) -> dict[str, Any]:
        msg_joint = self.piper.GetArmJointCtrl()
        msg_gripr = self.piper.GetArmGripperCtrl()
        return {
            "joint1": float(msg_joint.joint_ctrl.joint_1),
            "joint2": float(msg_joint.joint_ctrl.joint_2),
            "joint3": float(msg_joint.joint_ctrl.joint_3),
            "joint4": float(msg_joint.joint_ctrl.joint_4),
            "joint5": float(msg_joint.joint_ctrl.joint_5),
            "joint6": float(msg_joint.joint_ctrl.joint_6),
            "gripper": float(msg_gripr.gripper_ctrl.grippers_angle),
        }

    # 구버전 stub 유지
    def _get_half_turn_homings(self, positions):
        pass

    def _encode_sign(self, data_name: str, ids_values: dict[int, int]) -> dict[int, int]:
        return ids_values

    def _decode_sign(self, data_name: str, ids_values: dict[int, int]) -> dict[int, int]:
        return ids_values

    def _split_into_byte_chunks(self, value, length):
        pass

    @property
    def is_calibrated(self) -> bool:
        return True

    def set_slave(self):
        self.piper.MasterSlaveConfig(0xFC, 0, 0, 0)

    def set_master(self):
        self.piper.MasterSlaveConfig(0xFA, 0, 0, 0)

    def broadcast_ping(self, num_retry: int = 0, raise_on_error: bool = False) -> dict[int, int] | None:
        _ = num_retry
        _ = raise_on_error
        pass

    def configure_motors(self) -> None:
        pass

    # 신버전 MotorsBusBase 필수
    def read_calibration(self) -> dict[str, MotorCalibration]:
        return self.calibration
