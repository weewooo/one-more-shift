class_name NetRules
extends RefCounted
## Every number of the network layer in one place. docs/multiplayer/ARCHITECTURE.md explains them.

const MAX_PLAYERS := 2

# --- joining ---
const HELLO_TIMEOUT := 10.0        ## s until an open connection has to introduce itself
const DIAL_TIMEOUT := 20.0         ## s for one attempt to reach the host
const DIAL_TRIES := 3
const LOADING_SILENCE := 120.0     ## s a PC may stay silent while it loads
const REJOIN_SECONDS := 60.0       ## s a dropped player keeps his place
const REDIAL_EVERY := 6.0          ## s between two attempts (the lobby server allows 12 a minute)

# --- running match ---
const LOST_SILENCE := 5.0          ## s without a packet: "connection lost", the place is kept
const REDIAL_SILENCE := 8.0        ## s without a packet: the guest starts to dial again
const POSE_EVERY := 4              ## physics ticks between two poses (30 Hz)
const UNITS_EVERY := 6             ## physics ticks between two enemy packets (20 Hz)
const SCAN_EVERY := 6              ## physics ticks between two looks at shared values
const INTERP := 0.1                ## s others are shown behind the newest data
const INTERP_MAX := 0.2
const EXTRAPOLATE := 0.15

# --- what a guest may claim ---
const MAX_SPEED := 90.0            ## m/s, faster poses are ignored
const HIT_MEMORY := 0.5            ## s of enemy places the host remembers
const HIT_SLACK := 2.0             ## m between the claimed point and the remembered place of an enemy
const DUEL_MEMORY := 0.25
const DUEL_SLACK := 0.6
const FIRE_SLACK := 1.25           ## a weapon may appear this much faster because of jitter
const MAX_HIT := 1500.0            ## damage of one claim

# --- traffic guard ---
const ASKS_PER_SEC := 130.0        ## one packet per physics tick at most
const POSES_PER_SEC := 60.0
const BURST := 6.0                 ## s of traffic that may arrive at once after a stall
const PACKET := 1150               ## B, one datagram
const MAX_MESSAGE := 60000         ## B, largest reliable message
