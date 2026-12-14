from datetime import date
from pydantic import BaseModel, ConfigDict, Field


class RequestModel(BaseModel):
    model_config = ConfigDict(allow_inf_nan=False, str_max_length=2000)


class BMICreate(RequestModel):
    weight: float = Field(gt=0, le=1500)
    height_cm: float = Field(ge=1, le=400)


class BMIResponse(BaseModel):
    id: int
    weight: float
    height_cm: float
    bmi: float
    category: str

class CalorieCreate(RequestModel):
    age: int = Field(gt=0, le=150)
    gender: str
    height_cm: float = Field(ge=1, le=400)
    weight_kg: float = Field(gt=0, le=1500)
    activity_level: str
    goal: str

class WorkoutExerciseCreate(RequestModel):
    name: str = Field(
        ...,
        min_length=1,
        max_length=100
    )

    sets: int = Field(
        ...,
        ge=1,
        le=20
    )

    reps: int = Field(
        ...,
        ge=1,
        le=100
    )

    working_weight: float = Field(
        default=0,
        ge=0,
        le=500
    )


class WorkoutCreate(RequestModel):
    split: str = Field(
        ...,
        min_length=1,
        max_length=100
    )

    workout_day: str = Field(
        ...,
        min_length=1,
        max_length=50
    )
    workout_date: date
    exercises: list[WorkoutExerciseCreate] = Field(min_length=1, max_length=100)


class PersonalInfoUpdate(RequestModel):
    name: str
    date_of_birth: date | None = None
    gender: str | None = None


class PersonalInfoResponse(BaseModel):
    id: int
    firebase_uid: str
    name: str | None
    email: str

    class Config:
        from_attributes = True

class WeightCreate(RequestModel):
    weight: float = Field(gt=0, le=1500)

    notes: str | None = None

class WeightUpdate(WeightCreate):
    pass

class WaterCreate(RequestModel):
    amount_ml: int = Field(gt=0, le=100000)
    notes: str | None = None

class WaterUpdate(WaterCreate):
    pass

class BMIUpdate(BMICreate):
    pass

class CalorieUpdate(CalorieCreate):
    pass

class NotificationCreate(RequestModel):
    title: str
    message: str
    type: str


class NotificationResponse(BaseModel):
    id: int
    title: str
    message: str
    type: str
    is_read: bool
    created_at: date | None = None

    class Config:
        from_attributes = True
