from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class ActionProposal:
    kind: str
    target_id: str | None = None


@dataclass(frozen=True, slots=True)
class ActionResult:
    tick: int
    proposal: ActionProposal
    accepted: bool
    reason: str


@dataclass(frozen=True, slots=True)
class Factor:
    name: str
    points: int


@dataclass(frozen=True, slots=True)
class Candidate:
    goal: str
    destination: str
    proposal: ActionProposal
    factors: tuple[Factor, ...]
    tie_key: str = ""

    @property
    def score(self) -> int:
        return sum(factor.points for factor in self.factors)


@dataclass(frozen=True, slots=True)
class Decision:
    policy_id: str
    candidates: tuple[Candidate, ...]  # Policy places its choice first.

    def __post_init__(self) -> None:
        if not self.candidates:
            raise ValueError("Decision requires a selected candidate")

    @property
    def chosen(self) -> Candidate:
        return self.candidates[0]
