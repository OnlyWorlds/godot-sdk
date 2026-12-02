extends SceneTree
## Sign in with OnlyWorlds, walked whole against onlyworlds.com: the check a maintainer runs by hand before a release
## says the sign-in works, since a sign-in needs a person at a browser. Dry by default: it binds nothing, opens nothing
## and sends nothing, and prints what a live run would do.
##
##   godot --headless --path . --script res://demo/sign_in.gd                    dry
##   godot --headless --path . --script res://demo/sign_in.gd -- --live          the whole sign-in: a browser opens
##   ... -- --live --keep                                                        and the token is not revoked after
##   ... -- --live --base-url=https://<host>/api/v2                              another server (a test site)
##
## A live run prints the account's username, the scope, the token's end and how many worlds it lists, then reads the
## first listed world's change feed twice with the token (a head, then the 304 of a tag kept); never the token.
## Unless --keep, it then revokes the token, so the walk leaves no token named "A game" on the account page.

func _init() -> void:
	await process_frame   # the sign-in waits on frames, and TLS starts with the first one
	var args := OS.get_cmdline_user_args()
	var live := args.has("--live")
	var keep := args.has("--keep")
	var base := OWClient.DEFAULT_BASE_URL
	for a in args:
		if a.begins_with("--base-url="):
			base = a.substr(11)
	if not live:
		var shown := OWSignIn.begin(OWSignIn.GAMES_CLIENT_ID, "http://127.0.0.1:49152" + OWSignIn.GAMES_RETURN_PATH,
			{"scope": OWSignIn.READ_SCOPE, "base_url": base})
		print("dry: nothing bound, opened or sent.")
		print("A live run (-- --live) listens on 127.0.0.1 on a port the system picks and opens the browser on an address")
		print("such as this one (the port 49152 and this state are examples, used nowhere):")
		print("  ", shown.value.url if shown.ok else str(shown.error))
		quit(0 if shown.ok else 1)
		return
	print("Signing in with OnlyWorlds on ", base, ": press Continue in the browser (5 minutes at most).")
	var r := await OWSignIn.sign_in({"base_url": base,
		"on_listening": func(url: String): print("If no browser opened, open this address:\n  ", url),
		"on_browser_failed": func(): print("The browser could not be opened: open the address above by hand.")})
	if not r.ok:
		print("not signed in: ", r.error)
		quit(1)
		return
	var signed: OWSignIn.Result = r.value
	print("username:   ", signed.account.username)
	print("scope:      ", signed.scope)
	print("expires_at: ", signed.expires_at, " (", signed.expires_at_unix - int(Time.get_unix_time_from_system()), " s from now)")
	print("token_id:   ", signed.token_id)
	var me := OWClient.new({"api_key": signed.token, "base_url": base})
	var worlds := await me.list_account_worlds()
	print("worlds:     ", worlds.value.size() if worlds.ok else str(worlds.error))
	if worlds.ok and worlds.value.size() > 0:
		var wid := str(worlds.value[0].get("id", ""))
		var feed := OWClient.new({"api_key": signed.token, "base_url": base, "world": wid})
		var tip := await feed.changes_head()
		print("feed:       ", ("head %s on the first world listed" % tip.value.head) if tip.ok else str(tip.error))
		if tip.ok:
			var again := await feed.changes_head()
			print("feed again: ", ("unchanged (304)" if again.value.unchanged else "head %s" % again.value.head)
				if again.ok else str(again.error))
	if keep:
		print("kept: revoke it on the account page, or with OWClient.revoke_account_token(\"%s\")" % signed.token_id)
		quit(0)
		return
	if not (signed.token_id is String):
		print("revoked:    no: the answer carried no token id; end it on the account page")
		quit(1)
		return
	var gone := await me.revoke_account_token(signed.token_id)
	print("revoked:    ", "yes" if gone.ok else "no: " + str(gone.error))
	quit(0 if gone.ok else 1)
