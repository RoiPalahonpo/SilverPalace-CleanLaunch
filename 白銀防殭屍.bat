@echo off
net session>nul 2>&1||(powershell "start '%~f0' -Verb runas"&exit/b)
powershell -NoP "$g='SilverPalace';$a=0;if($p=gps ${g}Client-Win64* -EA 0){$t=@{};$p|%{$t[$_.Id]=$_.CPU};sleep 1;$p|%{if($c=gps -Id $_.Id -EA 0){$o=$t[$c.Id];if($c.CPU -ge 0 -and $o -ge 0 -and $c.CPU-$o -lt .01 -and $c.MainWindowHandle -eq 0){$c|kill -Fo -EA 0}else{$a=1}}}};if(!$a){kill -N ${g}Client,${g}MonitorGlobal -Fo -EA 0;sleep 2;start 'C:\Program Files\SilverPalaceLauncherGlobal\Launcher.exe'}"
