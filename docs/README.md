# Fenrir documentation

[Start the guide](guide/index.md) · [Language reference](../spec/tc1/SURFACE.md) · [Native setup](NATIVE_GUIDE.md) · [Repository walkthrough](WALKTHROUGH.md)

## Preview the guide

The Markdown in `docs/guide` works directly on GitHub. To get search,
chapter navigation and code copying, run these commands at the repository
root with Python 3 and pip.

```sh
python3 -m venv build/guide-env
build/guide-env/bin/python -m pip install -r docs/requirements.txt
build/guide-env/bin/mkdocs serve
```

Open [the local guide](http://127.0.0.1:8000/). Changes to guide pages
reload automatically.

## Add a chapter

Write a Markdown file in `docs/guide`, add it to `nav` in
[mkdocs.yml](../mkdocs.yml), and link it from the [guide index](guide/index.md).
Use relative Markdown links between chapters. Link to the repository for
code and reference material outside the guide.

Run `build/guide-env/bin/mkdocs build --strict` before committing.
The generated site goes into `build/guide`. Commit the Markdown and
configuration only.
