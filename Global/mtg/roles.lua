-- Who may do what. A player has a seat; a spectator is TTS's Grey and the Game Master its Black, because
-- TTS itself already shows hands by those colours. No TTS calls.
local Roles = {}

Roles.WATCHER, Roles.MASTER = "Grey", "Black"

-- On a seat's board: its player, the Game Master, and the host unless they are only watching.
function Roles.board(actor, isHost, seat)
  if actor == Roles.WATCHER then return false end
  return actor == Roles.MASTER or actor == seat or isHost == true
end

-- A seat's cannon: the same, but never the Game Master.
function Roles.cannon(actor, isHost, seat)
  return actor ~= Roles.MASTER and Roles.board(actor, isHost, seat)
end

-- What is on the community board for everyone who plays.
function Roles.shared(s, actor) return actor == Roles.MASTER or s.seats[actor] ~= nil end

-- The console and the settings. A host who watches keeps these, or the game could get stuck.
function Roles.console(actor, isHost) return isHost == true or actor == Roles.MASTER end

-- From Start or Set turn until New game nobody may change seats. rolling: the cannons roll for who goes first.
function Roles.locked(s, rolling) return s.turn ~= nil or rolling == true end

return Roles
