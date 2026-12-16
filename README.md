# MD Link Atlas

Run the wiki-link check from a Markdown knowledge base as a standalone PowerShell 7 command. It indexes notes and attachments, checks local `[[targets]]`, reports missing paths and ambiguous bare names with their source lines, and returns a failing exit status for CI. No account, network calls or note edits.

**Markdown 知识库双链检查** · 从日常笔记检查脚本整理而来。可检查中文文件名、别名、附件、目录前缀和重复的短文件名。指定笔记目录，文件留在本地。

```powershell
pwsh -NoProfile -File ./validate-obsidian-wikilinks.ps1 -VaultRoot ./examples
pwsh -NoProfile -File ./test.ps1
```

The example reports two files, three links and no findings. Omit the root to run this sample. Pass your own vault root to check a real folder. Use a trusted local directory. Output includes filenames and link targets.

Resolution checks the root path first, the source directory second and then a unique basename. Paths are case insensitive. The vault folder prefix and the .md extension are optional. Aliases, fragments and URL escapes are normalized before lookup. Triple-backtick blocks are skipped.

A clean scan exits 0. Findings exit 1. Totals cover the entire scan. Details are capped at 20 ambiguous and 100 missing targets. This is a wiki-link checker. It skips section validation and Markdown-style links such as `[guide](guide.md)`. Inline code and other Markdown constructs may yield false positives. Use explicit paths for duplicates.
