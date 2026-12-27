# 11. Models

*Made by contracts/design/generate.py. Do not edit; change the files in contracts/design instead.*

Which AI answers. Shows what each can do and where your text goes.

## Layout

- **With content:** one row per model with who runs it, what it can do and where the text goes. The chosen one carries the lit pixel. Below, what happens when a model does not answer: Mustard stops and says so, and never switches to another company by itself.
- **Empty:** the three planned providers and whether text leaves the device.

## States

| State | What it says | Buttons |
|---|---|---|
| Loading | **Asking which models are available**<br>Checking each provider | none |
| Empty | **No AI is connected**<br>Connect a provider and its models appear here. | none |
| Failure | **OmniRoute did not answer**<br>It may not be running on your Mac. Other providers still work. (`AI-01`) | Try again · See Problems |
| Success | Models by provider, what they can do, and whether text leaves the device | see layout |

## In this version

Works as designed, with real information only.
