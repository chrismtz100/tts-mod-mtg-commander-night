function act(player, event)
  Global.call("onPanelAction", {object = self, actor = player.color, host = player.host,
    id = event.id, event = event.event, value = event.value})
end