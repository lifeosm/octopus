export const home = {
  title: 'Your health history is yours.',
  intro: 'Octopus helps you see what Apple Health has recorded and choose what to bring to your Mac. Pick your metrics, choose how far back to go, and send them to indexit over your local network.',
  access: {
    title: 'Know what iOS is sharing.',
    text: 'See the first and last visible records and which months contain data. When iOS limits the history, Octopus shows where access starts.',
  },
  sharing: {
    title: 'You decide what travels.',
    text: 'Preview your history on iPhone or send a selection to a Mac you pair. You can disconnect either device whenever you want.',
  },
  steps: [
    { icon: 'connection', title: 'Connect your Mac', screen: 'connect', alt: 'Octopus opens on step 1, with instructions for showing and scanning the Mac pairing code.', text: 'Scan the QR code that indexit shows. The connection stays on your local network.' },
    { icon: 'sliders', title: 'Choose metrics', screen: 'metrics', alt: 'Step 2 lists the Apple Health metrics and controls to select or deselect them.', text: 'Keep all of them or pick a few. Change the choice later without pairing again.' },
    { icon: 'calendar', title: 'Export a period', screen: 'export-flow', alt: 'Step 3 shows the chosen metrics, period picker, and the Export to Mac button.', text: 'Take the last 30 days or your whole history. A longer period adds only what your Mac does not have.' },
  ],
}
