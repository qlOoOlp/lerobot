#!/usr/bin/env python

# 구버전 최대한 유지, 단 MODEL_BAUDRATE_TABLE 재정의 버그만 정리

# {baudrate: sdk_value} (현재 piper 경로에서는 사실상 미사용)
_BAUDRATE_CODE_TABLE = {
    1_000_000: 3,
    2_000_000: 4,
    3_000_000: 5,
    4_000_000: 6,
}

# {data_name: size_byte}
MODEL_ENCODINGS_TABLE = {}

MODEL_ENCODING_TABLE = {
    "AGILEX-M": MODEL_ENCODINGS_TABLE,
    "AGILEX-S": MODEL_ENCODINGS_TABLE,
}

# {model: model_resolution}
MODEL_RESOLUTION_TABLE = {
    "AGILEX-M": 4096,
    "AGILEX-S": 4096,
}

# {model: model_number}
MODEL_NUMBER_TABLE = {
    "AGILEX-M": 1190,
    "AGILEX-S": 1191,
}

# {model: available_operating_modes}
MODEL_OPERATING_MODES = {
    "AGILEX-M": [0, 1, 3, 4, 5, 16],
    "AGILEX-S": [0, 1, 3, 4, 5, 16],
}

# 구버전 값 유지 (piper_sdk 경로에서는 사실상 직접 사용 안 함)
MODEL_CONTROL_TABLE = {
    "AGILEX-M": 1190,
    "AGILEX-S": 1191,
}

# 버그 수정: 구버전 파일에서 아래가 잘못 재정의되어 있었음
MODEL_BAUDRATE_TABLE = {
    "AGILEX-M": _BAUDRATE_CODE_TABLE,
    "AGILEX-S": _BAUDRATE_CODE_TABLE,
}

AVAILABLE_BAUDRATES = [
    9_600,
    19_200,
    38_400,
    57_600,
    115_200,
    230_400,
    460_800,
    500_000,
    576_000,
    921_600,
    1_000_000,
    1_152_000,
    2_000_000,
    2_500_000,
    3_000_000,
    3_500_000,
    4_000_000,
]

INITIALIZE_POSITION = {
    "joint1": 0,
    "joint2": 0,
    "joint3": 0,
    "joint4": 0,
    "joint5": 0,
    "joint6": 0,
    "gripper": 0,
}
