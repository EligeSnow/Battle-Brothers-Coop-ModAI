param([Parameter(Mandatory=$true)][string]$World)
$ErrorActionPreference='Stop'
$s=[IO.File]::ReadAllText($World).Replace(([string][char]13+[char]10),[string][char]10)
function Replace-Unique([string]$from,[string]$to) {
    $from=$from.Replace(([string][char]13+[char]10),[string][char]10)
    $to=$to.Replace(([string][char]13+[char]10),[string][char]10)
    if ([regex]::Matches($script:s,[regex]::Escape($from)).Count -ne 1) {throw 'Expected travel seam missing'}
    $script:s=$script:s.Replace($from,$to)
}
$a=@'
				_s.Travel <- { X=x, Target=target, Arrived=false, Sync=sync,
					Started=this.Time.getRealTimeF(), Done=false, Witness=null, Revision=null, Settings=settings, Replans=0 };
				if (_s.Role == "party_B") _root.CoopQAGuestWorldAuthority <- true;
				this.setPause(false);
				this.World.setSpeedMult(2.0);
				player.setPath(path);
				this.logInfo("COOP_QA_CAMPAIGN_WORLD_MOVE_STARTED role=" + _s.Role + " target=" + x + ",-4");
'@
$b=@'
				_s.Travel <- { X=x, Target=target, Arrived=false, Sync=sync,
					Started=this.Time.getRealTimeF(), Done=false, Witness=null, Revision=null, Settings=settings, Replans=0,
					InitialPath=path, StartAt=null, Tracked=false, MarkerID=null, LastRemote=null };
				if (_s.Role == "party_B") _root.CoopQAGuestWorldAuthority <- true;
'@
Replace-Unique $a $b
$a=@'
			if (!t.Arrived)
'@
$b=@'
			if (t.InitialPath != null && t.StartAt == null)
				_root.coopNativePublishPosition("123,-4");
			if (!t.Tracked)
			{
				local stream = _root.coopNativeWorldSnapshot();
				if (stream != "UNAVAILABLE" && t.Sync.acceptSnapshotText(stream))
				{
					local marker = t.Sync.getRemoteEntity();
					local remote = marker == null ? null : marker.getTile();
					if (remote == null) throw "world-travel-live-marker";
					if (t.MarkerID == null) t.MarkerID = marker.getID();
					if (t.MarkerID != marker.getID()) throw "world-travel-new-marker-within-leg";
					local key = remote.Coords.X + "," + remote.Coords.Y;
					if (t.LastRemote != key)
					{
						t.LastRemote = key;
						this.logInfo("COOP_QA_CAMPAIGN_WORLD_TRACK role=" + _s.Role + " entity=" + t.MarkerID + " at=" + key);
					}
					if (t.StartAt == null && key == "123,-4")
						t.StartAt = this.Time.getRealTimeF() + 1.5;
				}
			}
			if (t.InitialPath != null)
			{
				if (t.StartAt == null || this.Time.getRealTimeF() < t.StartAt) return false;
				this.setPause(false);
				this.World.setSpeedMult(2.0);
				this.getPlayer().setPath(t.InitialPath);
				t.InitialPath = null;
				this.logInfo("COOP_QA_CAMPAIGN_WORLD_MOVE_STARTED role=" + _s.Role + " target=" + t.X + ",-4");
			}
			if (!t.Arrived)
'@
Replace-Unique $a $b
$a=@'
				if (!t.Sync.acceptSnapshotText(snapshot) || t.Sync.getRemoteEntity() == null)
					throw "world-travel-remote-representation";
				local remote = t.Sync.getRemoteEntity().getTile();
'@
$b=@'
				if (!t.Sync.acceptSnapshotText(snapshot) || t.Sync.getRemoteEntity() == null ||
					t.Sync.getRemoteEntity().getID() != t.MarkerID)
					throw "world-travel-remote-representation";
				local remote = t.Sync.getRemoteEntity().getTile();
				t.Tracked = true;
'@
Replace-Unique $a $b
[IO.File]::WriteAllText($World,$s)
