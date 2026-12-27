---- MODULE NakedABI ----
EXTENDS Naturals, Sequences, FiniteSets

CONSTANTS
    Tenants,          \* e.g. {1, 2}
    MemLimit,         \* per-tenant byte budget
    RingCap,          \* NakedBus SPSC capacity (16)
    ValidCaps         \* set of valid capability bits

VARIABLES
    state,            \* tenant -> {"unused", "ready", "running", "stopped"}
    caps,             \* tenant -> subset of ValidCaps
    memUsed,          \* tenant -> 0..MemLimit
    busQueue,         \* sequence of messages (bounded by RingCap)
    producer,         \* tenant ID producing on channel 0
    consumer          \* tenant ID consuming on channel 0

TypeOK ==
    /\ state \in [Tenants -> {"unused", "ready", "running", "stopped"}]
    /\ caps \in [Tenants -> SUBSET ValidCaps]
    /\ memUsed \in [Tenants -> 0..MemLimit]
    /\ Len(busQueue) <= RingCap
    /\ producer \in Tenants
    /\ consumer \in Tenants
    /\ producer /= consumer

Init ==
    /\ state = [t \in Tenants |-> "ready"]
    /\ caps = [t \in Tenants |-> ValidCaps]
    /\ memUsed = [t \in Tenants |-> 0]
    /\ busQueue = << >>
    /\ producer = CHOOSE t \in Tenants : TRUE
    /\ consumer = CHOOSE t \in Tenants : t /= producer

MemAlloc(t, sz) ==
    /\ state[t] \in {"ready", "running"}
    /\ "mem" \in caps[t]
    /\ sz > 0 /\ memUsed[t] + sz <= MemLimit
    /\ memUsed' = [memUsed EXCEPT ![t] = @ + sz]
    /\ UNCHANGED <<state, caps, busQueue, producer, consumer>>

MemFree(t, sz) ==
    /\ state[t] \in {"ready", "running"}
    /\ "mem" \in caps[t]
    /\ sz > 0 /\ sz <= memUsed[t]
    /\ memUsed' = [memUsed EXCEPT ![t] = @ - sz]
    /\ UNCHANGED <<state, caps, busQueue, producer, consumer>>

CapDrop(t, c) ==
    /\ c \in caps[t]
    /\ caps' = [caps EXCEPT ![t] = @ \ {c}]
    /\ UNCHANGED <<state, memUsed, busQueue, producer, consumer>>

BusSend(t, msg) ==
    /\ t = producer
    /\ "bus" \in caps[t]
    /\ Len(busQueue) < RingCap
    /\ busQueue' = Append(busQueue, msg)
    /\ UNCHANGED <<state, caps, memUsed, producer, consumer>>

BusRecv(t) ==
    /\ t = consumer
    /\ "bus" \in caps[t]
    /\ Len(busQueue) > 0
    /\ busQueue' = Tail(busQueue)
    /\ UNCHANGED <<state, caps, memUsed, producer, consumer>>

Next ==
    \/ \E t \in Tenants, sz \in 1..MemLimit : MemAlloc(t, sz) \/ MemFree(t, sz)
    \/ \E t \in Tenants, c \in ValidCaps : CapDrop(t, c)
    \/ \E t \in Tenants : BusSend(t, 1) \/ BusRecv(t)

Spec == Init /\ [][Next]_<<state, caps, memUsed, busQueue, producer, consumer>>

\* Safety invariants
MemBudgetInvariant == \A t \in Tenants : memUsed[t] <= MemLimit
RingBoundInvariant == Len(busQueue) <= RingCap
ValidCapsInvariant == \A t \in Tenants : caps[t] \subseteq ValidCaps
NoSelfChannel      == producer /= consumer

====
