# Generates raw Zira (female, en-US) WAV clips for the simulate voice bank.
# Pipeline provenance: see assets/audio/session1/LICENSE.txt ("SIMULATE VOICE BANK").
# Usage: .\generate_simulate_word_clips.ps1 -Words we,was,and,said -OutDir <dir>
param(
	[Parameter(Mandatory = $true)][string[]]$Words,
	[string]$OutDir = ".\_voice_raw"
)
Add-Type -AssemblyName System.Speech
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
foreach ($w in $Words) {
	$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
	$synth.SelectVoice("Microsoft Zira Desktop")
	$synth.Rate = -1
	$synth.Volume = 100
	$path = Join-Path $OutDir ("word_{0}_raw.wav" -f $w)
	$synth.SetOutputToWaveFile($path)
	$synth.Speak($w)
	$synth.SetOutputToNull()
	$synth.Dispose()
	Write-Output "generated $path voice=Zira Rate=-1"
}
