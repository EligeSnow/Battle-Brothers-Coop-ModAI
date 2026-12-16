/* Asset-only Battle Brothers menu entry; no native bridge or game state writes. */
var bbcoopNormalAutoReturn = false;
function bbcoopNormalOpenRole(module, action)
{
    openURL(action);
    if (bbcoopNormalAutoReturn)
    {
        window.setTimeout(function () {
            SQ.call(module.mSQHandle, 'onQuitButtonPressed');
        }, 350);
    }
}
function bbcoopNormalMenuShow(module)
{
    if (module.mBBCoopSetupDialog) return;
    var dialog = $('body').createPopupDialog("Co-op", "Private LAN playtest", null,
        "bbcoop-normal-dialog", true);
    dialog.addClass('bbcoop-normal-scrim');
    module.mBBCoopSetupDialog = dialog;

    var copy = $('<div class="bbcoop-normal-message text-font-normal"></div>');
    copy.append($('<div class="bbcoop-normal-title"></div>').text("Host or join a private LAN game"));
    copy.append($('<p></p>').text("Choose a role to open the co-op panel for that role."));
    copy.append($('<p></p>').text("If Windows has no co-op launcher registered, use the separate panel instead."));
    copy.append($('<p></p>').text(bbcoopNormalAutoReturn ?
        "This title screen closes when you choose Host or Join. The co-op lobby handles the rest." :
        "Close this title screen after you open the co-op lobby. Saved games are not changed."));
    dialog.addPopupDialogContent(copy);
    dialog.addPopupDialogButton("Host", "bbcoop-host-action", function () {
        bbcoopNormalOpenRole(module, "bbcoop-test://host");
    });
    dialog.addPopupDialogButton("Join", "bbcoop-join-action", function () {
        bbcoopNormalOpenRole(module, "bbcoop-test://join");
    });
    dialog.addPopupDialogButton("Back", "bbcoop-back-action", function (closed) {
        module.mBBCoopSetupDialog = null;
        closed.destroyPopupDialog();
    });
}

function bbcoopStyleNormalMenuButton(button)
{
    if (!button) return;
    // The button keeps the same frame and focus styling as the vanilla menu.
    if ($('#bbcoop-normal-style').length === 0)
    {
        $('<style id="bbcoop-normal-style"></style>').text(
            '.bbcoop-normal-scrim.ui-control{background-color:rgba(9,6,4,.78);}' +
            '.ui-control.popup-dialog.bbcoop-normal-dialog{width:50rem;max-width:88%;background:#251910;' +
            'border:.1rem solid #946b37;box-shadow:0 .5rem 2rem rgba(0,0,0,.8);}' +
            '.bbcoop-normal-dialog>.header{background:#302115;border-bottom:.1rem solid #654628;}' +
            '.bbcoop-normal-dialog>.content{height:auto;min-height:14rem;background:#251910;}' +
            '.bbcoop-normal-dialog>.footer{background:#251910;border-top:.1rem solid #654628;height:6.5rem;}' +
            '.bbcoop-normal-dialog>.footer .l-button-bar{width:100%;height:auto;text-align:center;}' +
            '.bbcoop-normal-dialog>.footer .l-button-bar>div{display:inline-block;width:12rem;vertical-align:middle;margin:.6rem .45rem;}' +
            '.bbcoop-normal-title{color:#e0b768;font-weight:bold;margin:0 0 .9rem 0;}' +
            '.bbcoop-normal-message{width:100%;padding:1.6rem 2.4rem;color:#eadbb8;font-size:1.65rem;line-height:1.45;white-space:normal;}' +
            '.bbcoop-normal-message p{margin:0 0 .8rem 0;white-space:normal;}' +
            '.bbcoop-normal-message p:last-child{color:#cab995;margin-bottom:0;}'
        ).appendTo('head');
    }
}
