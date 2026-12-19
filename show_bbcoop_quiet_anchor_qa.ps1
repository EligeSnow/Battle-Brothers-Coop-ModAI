[CmdletBinding()]
param([Parameter(Mandatory)]$Form)
$ErrorActionPreference='Stop'
if($Form -isnot [Windows.Forms.Form] -or $Form.Visible -or $Form.Opacity -ne 0 -or $Form.ShowInTaskbar){
    throw 'Only the invisible Battle Brothers QA anchor may be mapped.'
}
if(-not ('BBCoopQuietAnchor.Native' -as [type])){
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace BBCoopQuietAnchor {
    public static class Native {
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll", EntryPoint="GetWindowLongW")] static extern int GetWindowLong(IntPtr h, int index);
        [DllImport("user32.dll", EntryPoint="SetWindowLongW")] static extern int SetWindowLong(IntPtr h, int index, int value);
        [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int command);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
        public static bool MapWithoutActivation(IntPtr h) {
            SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x08000000 | 0x00000080);
            if ((GetWindowLong(h, -20) & 0x08000000) == 0) return false;
            ShowWindow(h, 4);
            return IsWindowVisible(h) && GetForegroundWindow() != h;
        }
    }
}
'@
}
if(![BBCoopQuietAnchor.Native]::MapWithoutActivation($Form.Handle)){
    throw 'Could not map the invisible reference without activation.'
}
[Windows.Forms.Application]::DoEvents()