import os
from datetime import date

from fastapi import FastAPI, Depends, HTTPException
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from database import Base, engine, get_db
from auth import verify_firebase_token

from models import (
    User,
    HealthRecord,
    CalorieRecord,
    Workout,
    Exercise,
    WorkoutSet,
    WeightLog,
    WaterLog,
    Notification,
)

from schemas import (
    BMICreate,
    CalorieCreate,
    WorkoutCreate,
    PersonalInfoUpdate,
    WeightCreate,
    WeightUpdate,
    WaterCreate,
    WaterUpdate,
    BMIUpdate,
    CalorieUpdate,
    NotificationCreate,
)
from journal import router as journal_router

if not os.getenv("VERCEL"):
    Base.metadata.create_all(bind=engine)
app = FastAPI(
    title="FitFlow API",
    version="2.0.0",
    openapi_url=None if os.getenv("VERCEL") else "/openapi.json",
)
app.include_router(journal_router)


@app.middleware("http")
async def private_responses(request, call_next):
    response = await call_next(request)
    response.headers["Cache-Control"] = "no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    return response


@app.exception_handler(RequestValidationError)
async def invalid_input(request, exc):
    # FastAPI's default validation response includes submitted field values.
    return JSONResponse({"detail": "Invalid request data"}, status_code=422)


@app.exception_handler(SQLAlchemyError)
async def database_error(request, exc):
    return JSONResponse({"detail": "Database unavailable"}, status_code=503)


@app.get("/")
def root():
    return {
        "message": "FitFlow API is running"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy"
    }

@app.get("/ready")
def readiness(db: Session = Depends(get_db)):
    try:
        db.execute(text("SELECT key FROM fitflow_journal LIMIT 0"))
        db.execute(text("SELECT id FROM users LIMIT 0"))
    except SQLAlchemyError:
        raise HTTPException(503, "Database unavailable") from None
    return {"status": "ready"}


@app.get("/me")
def get_current_user(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")
    email = firebase_user.get("email")
    name = firebase_user.get("name")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        user = User(
            firebase_uid=firebase_uid,
            email=email,
            name=name,
        )

        db.add(user)
        db.commit()
        db.refresh(user)

    return {
        "id": user.id,
        "firebase_uid": user.firebase_uid,
        "email": user.email,
        "name": user.name,
        "created_at": user.created_at,
    }

@app.post("/health/bmi")
def save_bmi(
    bmi_data: BMICreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")
    email = firebase_user.get("email")
    name = firebase_user.get("name")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        user = User(
            firebase_uid=firebase_uid,
            email=email,
            name=name,
        )

        db.add(user)
        db.commit()
        db.refresh(user)

    height_m = bmi_data.height_cm / 100

    bmi = round(
        bmi_data.weight / (height_m ** 2),
        2,
    )

    if bmi < 18.5:
        category = "Underweight"
    elif bmi < 25:
        category = "Normal"
    elif bmi < 30:
        category = "Overweight"
    else:
        category = "Obese"

    health_record = HealthRecord(
        user_id=user.id,
        weight=bmi_data.weight,
        height_cm=bmi_data.height_cm,
        bmi=bmi,
    )

    db.add(health_record)
    db.commit()
    db.refresh(health_record)

    return {
        "id": health_record.id,
        "weight": health_record.weight,
        "height_cm": health_record.height_cm,
        "bmi": health_record.bmi,
        "category": category,
        "created_at": health_record.created_at,
    }

@app.get("/health/bmi")
def get_bmi_history(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    records = (
        db.query(HealthRecord)
        .filter(
            HealthRecord.user_id == user.id,
            HealthRecord.bmi.isnot(None),
        )
        .order_by(HealthRecord.created_at.desc())
        .all()
    )

    return [
        {
            "id": record.id,
            "weight": record.weight,
            "height_cm": record.height_cm,
            "bmi": record.bmi,
            "created_at": record.created_at,
        }
        for record in records
    ]

@app.post("/health/calories")
def save_calories(
    calorie_data: CalorieCreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    if calorie_data.gender.lower() == "male":
        bmr = (
            (10 * calorie_data.weight_kg)
            + (6.25 * calorie_data.height_cm)
            - (5 * calorie_data.age)
            + 5
        )
    else:
        bmr = (
            (10 * calorie_data.weight_kg)
            + (6.25 * calorie_data.height_cm)
            - (5 * calorie_data.age)
            - 161
        )

    activity_multipliers = {
        "Sedentary": 1.2,
        "Lightly Active": 1.375,
        "Moderately Active": 1.55,
        "Very Active": 1.725,
        "Extra Active": 1.9,
    }

    multiplier = activity_multipliers.get(
        calorie_data.activity_level,
        1.2,
    )

    maintenance_calories = bmr * multiplier

    target_calories = maintenance_calories

    if calorie_data.goal == "Lose Weight":
        target_calories -= 500

    elif calorie_data.goal == "Gain Weight":
        target_calories += 500

    if target_calories < 1200:
        target_calories = 1200

    record = CalorieRecord(
        user_id=user.id,
        age=calorie_data.age,
        gender=calorie_data.gender,
        height_cm=calorie_data.height_cm,
        weight_kg=calorie_data.weight_kg,
        activity_level=calorie_data.activity_level,
        goal=calorie_data.goal,
        bmr=round(bmr, 2),
        maintenance_calories=round(
            maintenance_calories,
            2,
        ),
        target_calories=round(
            target_calories,
            2,
        ),
    )

    db.add(record)
    db.commit()
    db.refresh(record)

    return {
        "id": record.id,
        "age": record.age,
        "gender": record.gender,
        "height_cm": record.height_cm,
        "weight_kg": record.weight_kg,
        "activity_level": record.activity_level,
        "goal": record.goal,
        "bmr": record.bmr,
        "maintenance_calories": record.maintenance_calories,
        "target_calories": record.target_calories,
        "created_at": record.created_at,
    }

@app.get("/health/calories")
def get_calorie_history(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    records = (
        db.query(CalorieRecord)
        .filter(CalorieRecord.user_id == user.id)
        .order_by(CalorieRecord.created_at.desc())
        .all()
    )

    return [
        {
            "id": record.id,
            "age": record.age,
            "gender": record.gender,
            "height_cm": record.height_cm,
            "weight_kg": record.weight_kg,
            "activity_level": record.activity_level,
            "goal": record.goal,
            "bmr": record.bmr,
            "maintenance_calories": record.maintenance_calories,
            "target_calories": record.target_calories,
            "created_at": record.created_at,
        }
        for record in records
    ]

@app.post("/workouts")
def create_workout(
    workout_data: WorkoutCreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")
    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )
    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )
    if not workout_data.exercises:
        raise HTTPException(
            status_code=400,
            detail="Workout must contain at least one exercise",
        )
    try:
        workout = Workout(
            user_id=user.id,
            split=workout_data.split,
            workout_day=workout_data.workout_day,
            workout_date=workout_data.workout_date,
        )
        db.add(workout)
        db.flush()
        for exercise_data in workout_data.exercises:
            exercise = Exercise(
                workout_id=workout.id,
                name=exercise_data.name,
            )
            db.add(exercise)
            db.flush()
            for set_number in range(
                1,
                exercise_data.sets + 1,
            ):
                workout_set = WorkoutSet(
                    exercise_id=exercise.id,
                    set_number=set_number,
                    reps=exercise_data.reps,
                    weight=exercise_data.working_weight,
                )

                db.add(workout_set)

        db.commit()
        db.refresh(workout)

        return {
            "message": "Workout saved successfully",
            "workout_id": workout.id,
            "split": workout.split,
            "workout_day": workout.workout_day,
            "workout_date": workout.workout_date,
            "exercise_count": len(
                workout_data.exercises
            ),
        }

    except SQLAlchemyError:
        db.rollback()
        raise

@app.get("/workouts")
def get_workouts(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    workouts = (
        db.query(Workout)
        .filter(Workout.user_id == user.id)
        .order_by(Workout.created_at.desc())
        .all()
    )

    result = []

    for workout in workouts:
        exercise_list = []

        for exercise in workout.exercises:
            sets_list = []

            for workout_set in exercise.sets:
                sets_list.append({
                    "set_number": workout_set.set_number,
                    "reps": workout_set.reps,
                    "weight": workout_set.weight,
                })

            exercise_list.append({
                "id": exercise.id,
                "name": exercise.name,
                "sets": sets_list,
            })

        result.append({
            "id": workout.id,
            "split": workout.split,
            "workout_day": workout.workout_day,
            "workout_date": workout.workout_date,
            "created_at": workout.created_at,
            "exercises": exercise_list,
        })

    return result

@app.get("/profile")
def get_profile(
    decoded_token: dict = Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = decoded_token["uid"]

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if not user:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    return {
        "id": user.id,
        "firebase_uid": user.firebase_uid,
        "name": user.name,
        "email": user.email,
        "date_of_birth": user.date_of_birth,
        "gender": user.gender,
    }
@app.put("/profile")
def update_profile(
    profile_data: PersonalInfoUpdate,
    decoded_token: dict = Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = decoded_token["uid"]

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if not user:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    cleaned_name = profile_data.name.strip()

    if not cleaned_name:
        raise HTTPException(
            status_code=400,
            detail="Name cannot be empty",
        )

    user.name = cleaned_name
    user.date_of_birth = profile_data.date_of_birth
    user.gender = profile_data.gender

    db.commit()
    db.refresh(user)

    return {
        "message": "Profile updated successfully",
        "user": {
            "id": user.id,
            "firebase_uid": user.firebase_uid,
            "name": user.name,
            "email": user.email,
            "date_of_birth": user.date_of_birth,
            "gender": user.gender,
        },
    }

@app.post("/weight")
def save_weight(
    weight_data: WeightCreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    weight_log = WeightLog(
        user_id=user.id,
        weight=weight_data.weight,
        notes=weight_data.notes,
        logged_at=date.today(),
    )

    db.add(weight_log)
    db.commit()
    db.refresh(weight_log)

    return {
        "message": "Weight saved successfully",
        "id": weight_log.id,
        "weight": weight_log.weight,
        "notes": weight_log.notes,
        "logged_at": weight_log.logged_at,
        "created_at": weight_log.created_at,
    }

@app.get("/weight/history")
def get_weight_history(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    records = (
    db.query(WeightLog)
    .filter(WeightLog.user_id == user.id)
    .order_by(
        WeightLog.created_at.desc(),
        WeightLog.id.desc(),
    )
    .all()
)

    return [
        {
            "id": record.id,
            "weight": record.weight,
            "notes": record.notes,
            "logged_at": record.logged_at,
            "created_at": record.created_at,
        }
        for record in records
    ]

@app.put("/weight/{weight_id}")
def update_weight(
    weight_id: int,
    weight_data: WeightUpdate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(WeightLog)
        .filter(
            WeightLog.id == weight_id,
            WeightLog.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(
            status_code=404,
            detail="Weight record not found",
        )

    record.weight = weight_data.weight
    record.notes = weight_data.notes

    db.commit()
    db.refresh(record)

    return {
        "message": "Weight updated successfully",
        "id": record.id,
        "weight": record.weight,
        "notes": record.notes,
        "logged_at": record.logged_at,
        "created_at": record.created_at,
    }


@app.delete("/weight/{weight_id}")
def delete_weight(
    weight_id: int,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(WeightLog)
        .filter(
            WeightLog.id == weight_id,
            WeightLog.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(
            status_code=404,
            detail="Weight record not found",
        )

    db.delete(record)
    db.commit()

    return {
        "message": "Weight deleted successfully"
    }

@app.get("/weight/latest")
def get_latest_weight(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(WeightLog)
        .filter(WeightLog.user_id == user.id)
        .order_by(
            WeightLog.created_at.desc(),
            WeightLog.id.desc(),
        )
        .first()
    )

    if record is None:
        return None

    return {
        "id": record.id,
        "weight": record.weight,
        "notes": record.notes,
        "logged_at": record.logged_at,
        "created_at": record.created_at,
    }

@app.post("/water")
def save_water(
    water_data: WaterCreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    water_log = WaterLog(
        user_id=user.id,
        amount_ml=water_data.amount_ml,
        notes=water_data.notes,
        logged_at=date.today(),
    )

    db.add(water_log)
    db.commit()
    db.refresh(water_log)

    return {
        "message": "Water intake saved successfully",
        "id": water_log.id,
        "amount_ml": water_log.amount_ml,
        "notes": water_log.notes,
        "logged_at": water_log.logged_at,
        "created_at": water_log.created_at,
    }
@app.get("/water/history")
def get_water_history(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    records = (
        db.query(WaterLog)
        .filter(WaterLog.user_id == user.id)
        .order_by(
            WaterLog.created_at.desc(),
            WaterLog.id.desc(),
        )
        .all()
    )

    return [
        {
            "id": record.id,
            "amount_ml": record.amount_ml,
            "notes": record.notes,
            "logged_at": record.logged_at,
            "created_at": record.created_at,
        }
        for record in records
    ]

@app.get("/water/today")
def get_today_water(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    today_logs = (
        db.query(WaterLog)
        .filter(
            WaterLog.user_id == user.id,
            WaterLog.logged_at == date.today(),
        )
        .all()
    )

    consumed = sum(log.amount_ml for log in today_logs)

    goal = 3000

    remaining = max(goal - consumed, 0)

    percentage = min(round((consumed / goal) * 100), 100)

    glasses = round(consumed / 250, 1)

    return {
        "goal_ml": goal,
        "consumed_ml": consumed,
        "remaining_ml": remaining,
        "percentage": percentage,
        "glasses": glasses,
        "entry_count": len(today_logs),
    }

@app.put("/water/{water_id}")
def update_water(
    water_id: int,
    water_data: WaterUpdate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(WaterLog)
        .filter(
            WaterLog.id == water_id,
            WaterLog.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(
            status_code=404,
            detail="Water record not found",
        )

    record.amount_ml = water_data.amount_ml
    record.notes = water_data.notes

    db.commit()
    db.refresh(record)

    return {
        "message": "Water entry updated successfully",
        "id": record.id,
        "amount_ml": record.amount_ml,
        "notes": record.notes,
        "logged_at": record.logged_at,
        "created_at": record.created_at,
    }

@app.delete("/water/{water_id}")
def delete_water(
    water_id: int,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(WaterLog)
        .filter(
            WaterLog.id == water_id,
            WaterLog.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(
            status_code=404,
            detail="Water record not found",
        )

    db.delete(record)
    db.commit()

    return {
        "message": "Water entry deleted successfully"
    }

@app.put("/health/bmi/{record_id}")
def update_bmi(
    record_id: int,
    bmi_data: BMIUpdate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(status_code=404, detail="User not found")

    record = (
        db.query(HealthRecord)
        .filter(
            HealthRecord.id == record_id,
            HealthRecord.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(status_code=404, detail="BMI record not found")

    height_m = bmi_data.height_cm / 100

    bmi = round(
        bmi_data.weight / (height_m * height_m),
        2,
    )

    record.weight = bmi_data.weight
    record.height_cm = bmi_data.height_cm
    record.bmi = bmi

    db.commit()
    db.refresh(record)

    return {
        "message": "BMI updated successfully",
        "record": {
            "id": record.id,
            "weight": record.weight,
            "height_cm": record.height_cm,
            "bmi": record.bmi,
            "created_at": record.created_at,
        },
    }

@app.delete("/health/bmi/{record_id}")
def delete_bmi(
    record_id: int,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(status_code=404, detail="User not found")

    record = (
        db.query(HealthRecord)
        .filter(
            HealthRecord.id == record_id,
            HealthRecord.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(status_code=404, detail="BMI record not found")

    db.delete(record)
    db.commit()

    return {"message": "BMI deleted successfully"}


@app.put("/health/calories/{record_id}")
def update_calories(
    record_id: int,
    calorie_data: CalorieUpdate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(CalorieRecord)
        .filter(
            CalorieRecord.id == record_id,
            CalorieRecord.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(
            status_code=404,
            detail="Calorie record not found",
        )

    if calorie_data.gender.lower() == "male":
        bmr = (
            (10 * calorie_data.weight_kg)
            + (6.25 * calorie_data.height_cm)
            - (5 * calorie_data.age)
            + 5
        )
    else:
        bmr = (
            (10 * calorie_data.weight_kg)
            + (6.25 * calorie_data.height_cm)
            - (5 * calorie_data.age)
            - 161
        )

    activity_multipliers = {
        "Sedentary": 1.2,
        "Lightly Active": 1.375,
        "Moderately Active": 1.55,
        "Very Active": 1.725,
        "Extra Active": 1.9,
    }

    multiplier = activity_multipliers.get(
        calorie_data.activity_level,
        1.2,
    )

    maintenance_calories = bmr * multiplier

    target_calories = maintenance_calories

    if calorie_data.goal == "Lose Weight":
        target_calories -= 500
    elif calorie_data.goal == "Gain Weight":
        target_calories += 500

    if target_calories < 1200:
        target_calories = 1200

    record.age = calorie_data.age
    record.gender = calorie_data.gender
    record.height_cm = calorie_data.height_cm
    record.weight_kg = calorie_data.weight_kg
    record.activity_level = calorie_data.activity_level
    record.goal = calorie_data.goal
    record.bmr = round(bmr, 2)
    record.maintenance_calories = round(
        maintenance_calories,
        2,
    )
    record.target_calories = round(
        target_calories,
        2,
    )

    db.commit()
    db.refresh(record)

    return {
        "message": "Calorie record updated successfully",
        "id": record.id,
        "age": record.age,
        "gender": record.gender,
        "height_cm": record.height_cm,
        "weight_kg": record.weight_kg,
        "activity_level": record.activity_level,
        "goal": record.goal,
        "bmr": record.bmr,
        "maintenance_calories": record.maintenance_calories,
        "target_calories": record.target_calories,
        "created_at": record.created_at,
    }

@app.delete("/health/calories/{record_id}")
def delete_calories(
    record_id: int,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    record = (
        db.query(CalorieRecord)
        .filter(
            CalorieRecord.id == record_id,
            CalorieRecord.user_id == user.id,
        )
        .first()
    )

    if record is None:
        raise HTTPException(
            status_code=404,
            detail="Calorie record not found",
        )

    db.delete(record)
    db.commit()

    return {
        "message": "Calorie record deleted successfully"
    }

@app.delete("/workouts/{workout_id}")
def delete_workout(
    workout_id: int,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = db.query(User).filter(
        User.firebase_uid == firebase_uid
    ).first()

    if user is None:
        raise HTTPException(status_code=404, detail="User not found")

    workout = db.query(Workout).filter(
        Workout.id == workout_id,
        Workout.user_id == user.id,
    ).first()

    if workout is None:
        raise HTTPException(status_code=404, detail="Workout not found")

    db.delete(workout)
    db.commit()

    return {"message": "Workout deleted successfully"}

@app.put("/workouts/{workout_id}")
def update_workout(
    workout_id: int,
    workout_data: WorkoutCreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = db.query(User).filter(
        User.firebase_uid == firebase_uid
    ).first()

    if user is None:
        raise HTTPException(status_code=404, detail="User not found")

    workout = db.query(Workout).filter(
        Workout.id == workout_id,
        Workout.user_id == user.id,
    ).first()

    if workout is None:
        raise HTTPException(status_code=404, detail="Workout not found")

    workout.split = workout_data.split
    workout.workout_day = workout_data.workout_day
    workout.workout_date = workout_data.workout_date

    workout.exercises.clear()

    db.flush()

    for exercise_data in workout_data.exercises:
        exercise = Exercise(
            workout=workout,
            name=exercise_data.name,
        )

        db.add(exercise)
        db.flush()

        for i in range(exercise_data.sets):
            db.add(
                WorkoutSet(
                    exercise=exercise,
                    set_number=i + 1,
                    reps=exercise_data.reps,
                    weight=exercise_data.working_weight,
                )
            )

    db.commit()

    return {
        "message": "Workout updated successfully",
    }


@app.post("/notifications")
def create_notification(
    notification: NotificationCreate,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    new_notification = Notification(
        user_id=user.id,
        title=notification.title,
        message=notification.message,
        type=notification.type,
    )

    db.add(new_notification)
    db.commit()
    db.refresh(new_notification)

    return {
        "message": "Notification created successfully",
        "notification": {
            "id": new_notification.id,
            "title": new_notification.title,
            "message": new_notification.message,
            "type": new_notification.type,
            "is_read": new_notification.is_read,
            "created_at": new_notification.created_at,
        },
    }



@app.get("/notifications")
def get_notifications(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    notifications = (
        db.query(Notification)
        .filter(Notification.user_id == user.id)
        .order_by(Notification.created_at.desc())
        .all()
    )

    return [
        {
            "id": n.id,
            "title": n.title,
            "message": n.message,
            "type": n.type,
            "is_read": n.is_read,
            "created_at": n.created_at,
        }
        for n in notifications
    ]

@app.patch("/notifications/read-all")
def mark_all_notifications_read(
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    notifications = (
        db.query(Notification)
        .filter(
            Notification.user_id == user.id,
            Notification.is_read == False,
        )
        .all()
    )

    for notification in notifications:
        notification.is_read = True

    db.commit()

    return {
        "message": "All notifications marked as read",
    }


@app.delete("/notifications/{notification_id}")
def delete_notification(
    notification_id: int,
    firebase_user=Depends(verify_firebase_token),
    db: Session = Depends(get_db),
):
    firebase_uid = firebase_user.get("uid")

    user = (
        db.query(User)
        .filter(User.firebase_uid == firebase_uid)
        .first()
    )

    if user is None:
        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    notification = (
        db.query(Notification)
        .filter(
            Notification.id == notification_id,
            Notification.user_id == user.id,
        )
        .first()
    )

    if notification is None:
        raise HTTPException(
            status_code=404,
            detail="Notification not found",
        )

    db.delete(notification)

    db.commit()

    return {
        "message": "Notification deleted successfully",
    }
