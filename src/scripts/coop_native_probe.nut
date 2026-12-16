// Diagnostic script for the exact-build native registration path.
// It is mounted only in the isolated test copy.
local gt = this.getroottable();
if ("coopNativePing" in gt)
{
    this.logInfo("COOP_NATIVE_PING " + gt.coopNativePing());
    if ("coopNativeDescribeArg" in gt)
    {
        this.logInfo("COOP_NATIVE_ARG " + gt.coopNativeDescribeArg("hello"));
    }
    if ("coopNativeEcho" in gt)
    {
        this.logInfo("COOP_NATIVE_ECHO " + gt.coopNativeEcho("hello"));
    }
    if ("coopNativePublishPosition" in gt && "coopNativeSnapshot" in gt &&
        (!("coopNativeSessionState" in gt) || gt.coopNativeSessionState() == "DEVELOPMENT"))
    {
        this.logInfo("COOP_NATIVE_MOVE " + gt.coopNativePublishPosition("7,4"));
        this.logInfo("COOP_NATIVE_SNAPSHOT " + gt.coopNativeSnapshot());
    }
}
else
{
    this.logWarning("COOP_NATIVE_PING_UNAVAILABLE");
}
