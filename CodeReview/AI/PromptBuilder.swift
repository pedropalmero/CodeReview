import Foundation

enum PromptBuilder {
    static func build(
        metadata: ReviewMetadata,
        diff: String,
        projectGuidelines: String?
    ) -> String {
        var lines: [String] = []

        lines.append("You are an expert code reviewer.")
        lines.append("")
        lines.append("PROJECT: \(metadata.repositoryName)")
        lines.append("SCOPE: \(scopeDescription(for: metadata.scope))")
        lines.append("")
        lines.append("## DIFF")
        lines.append("")
        lines.append("```diff")
        lines.append(diff)
        lines.append("```")
        lines.append("")

        if let guidelines = projectGuidelines {
            lines.append("## PROJECT GUIDELINES")
            lines.append("")
            lines.append(guidelines)
            lines.append("")
        }

        lines.append("## REVIEW INSTRUCTIONS")
        lines.append("")
        lines.append("Evaluate the code across these dimensions:")
        lines.append("1. **Functionality** — Does it work? Logic errors?")
        lines.append("2. **Code Quality** — Readability, duplication, maintainability")
        lines.append("3. **Security** — Vulnerabilities, auth, input validation")
        lines.append("4. **Performance** — Efficiency, algorithms, resource usage")
        lines.append("5. **Tests** — Coverage, edge cases")
        lines.append("6. **Error Handling** — Proper exception handling, fail-fast")
        lines.append("7. **Regressions** — Backward compatibility, breaking changes")
        lines.append("8. **Guidelines** — Follows project conventions")
        lines.append("")
        lines.append("## OUTPUT FORMAT")
        lines.append("")
        lines.append("Respond with exactly these sections:")
        lines.append("")
        lines.append("### Summary")
        lines.append("[2-3 sentence summary]")
        lines.append("")
        lines.append("### Strengths")
        lines.append("- [Positive aspect]")
        lines.append("")
        lines.append("### Issues")
        lines.append("")
        lines.append("#### Issue 1: [Title]")
        lines.append("**File**: src/foo.ts:42")
        lines.append("**Severity**: high|medium|low")
        lines.append("[Description]")
        lines.append("")
        lines.append("### Recommendations")
        lines.append("- [Actionable suggestion]")

        return lines.joined(separator: "\n")
    }

    private static func scopeDescription(for scope: ReviewScope) -> String {
        switch scope {
        case .branch(let head, let base):
            return "\(head) → \(base)"
        case .githubPR(let url, let number, _):
            return "PR #\(number) (\(url))"
        }
    }
}
