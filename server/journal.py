"""Per-account journal. A deleted row retains only the revision to prevent resurrection."""
from datetime import date
from typing import Annotated, Literal
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field, model_validator
from sqlalchemy import BigInteger, Column, DDL, ForeignKey, Integer, JSON, String, event
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session

from auth import verify_firebase_token
from database import Base, get_db
from models import Notification, User

router = APIRouter()


class Entry(Base):
    __tablename__ = "fitflow_journal"
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    key = Column(String(64), primary_key=True)
    revision = Column(BigInteger, nullable=False)
    payload = Column(JSON)


# The FastAPI database owner handles access. No anonymous Supabase REST policies.
event.listen(Entry.__table__, "after_create", DDL(
    "ALTER TABLE fitflow_journal ENABLE ROW LEVEL SECURITY"
).execute_if(dialect="postgresql"))


class Strict(BaseModel):
    model_config = ConfigDict(extra="forbid", allow_inf_nan=False, str_strip_whitespace=True)


Text = Annotated[str, Field(min_length=1, max_length=160)]
Macro = Annotated[float, Field(ge=0, le=5000)]


class Meal(Strict):
    kind: Literal["meal"]
    day: date
    slot: Literal["Breakfast", "Lunch", "Dinner", "Snack"]
    planned: bool
    name: Text
    unit: Text
    source: Text
    kcal: float = Field(ge=0, le=50000)
    protein: Macro
    carbs: Macro
    fat: Macro
    qty: float = Field(gt=0, le=100)


class Measure(Strict):
    kind: Literal["measure"]
    day: date
    metric: Literal["Waist", "Chest", "Hips", "Arm", "Thigh", "Neck"]
    cm: float = Field(gt=0, le=400)


class Goals(Strict):
    kind: Literal["goals"]
    kcal: int = Field(ge=1, le=50000)
    protein: int = Field(ge=1, le=2000)
    carbs: int = Field(ge=1, le=2000)
    fat: int = Field(ge=1, le=2000)
    sessions: int = Field(ge=1, le=7)
    diet: Literal["Any", "Vegetarian", "Vegan"]
    focus: Literal["Strength", "Fitness", "Muscle"]


class Change(Strict):
    key: str = Field(pattern=r"^[a-zA-Z0-9_-]{1,64}$")
    revision: int = Field(gt=0, lt=2**62)
    payload: Annotated[Meal | Measure | Goals, Field(discriminator="kind")] | None

    @model_validator(mode="after")
    def goals_key(self):
        if self.payload and (self.key == "goals") != isinstance(self.payload, Goals):
            raise ValueError("Reserved key")
        return self


def owner(firebase_user=Depends(verify_firebase_token), db: Session = Depends(get_db)):
    account = db.query(User).filter_by(firebase_uid=firebase_user["uid"]).first()
    if not account:
        raise HTTPException(404, "Initialize profile first")
    return account.id


@router.post("/v2/sync", response_model=list[Change])
def sync(changes: Annotated[list[Change], Field(max_length=200)],
         uid: int = Depends(owner), db: Session = Depends(get_db)):
    insert = sqlite_insert if db.get_bind().dialect.name == "sqlite" else pg_insert
    for change in changes:
        stmt = insert(Entry).values(user_id=uid, **change.model_dump(mode="json"))
        db.execute(stmt.on_conflict_do_update(
            index_elements=[Entry.user_id, Entry.key],
            set_={"revision": stmt.excluded.revision, "payload": stmt.excluded.payload},
            where=Entry.revision < stmt.excluded.revision,
        ))
    db.commit()
    return [Change.model_validate(row, from_attributes=True)
            for row in db.query(Entry).filter_by(user_id=uid)]


@router.patch("/notifications/{notification_id}/read")
def mark_read(notification_id: int, uid: int = Depends(owner), db: Session = Depends(get_db)):
    item = db.query(Notification).filter_by(user_id=uid, id=notification_id).first()
    if not item:
        raise HTTPException(404, "Notification not found")
    item.is_read = True
    db.commit()
    return {"is_read": True}
