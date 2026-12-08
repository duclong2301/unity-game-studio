// Editor-only build entry points for headless CLI runs.
// Copy to Assets/Editor/CliBuild.cs. Never ships in a player build, so plain
// Debug.Log is fine here — GFLog is for runtime code.
//
//   Unity.exe -batchmode -quit -nographics -projectPath <proj> \
//     -buildTarget Android -executeMethod CliBuild.Android \
//     -accept-apiupdate -logFile -

#nullable enable

using System;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

public static class CliBuild
{
    private const string OutputRoot = "Builds";

    public static void Android() =>
        Run(BuildTarget.Android, $"{OutputRoot}/Android/{Name()}.apk");

    public static void StandaloneWindows64() =>
        Run(BuildTarget.StandaloneWindows64, $"{OutputRoot}/Win64/{Name()}.exe");

    public static void iOS() =>
        Run(BuildTarget.iOS, $"{OutputRoot}/iOS");

    /// <summary>
    /// Builds whatever target the active Build Profile selected
    /// (set on the command line with -activeBuildProfile).
    /// </summary>
    public static void FromActiveProfile() =>
        Run(EditorUserBuildSettings.activeBuildTarget,
            $"{OutputRoot}/{EditorUserBuildSettings.activeBuildTarget}/{Name()}");

    private static void Run(BuildTarget target, string locationPathName)
    {
        string[] scenes = EditorBuildSettings.scenes
            .Where(s => s.enabled)
            .Select(s => s.path)
            .ToArray();

        if (scenes.Length == 0)
        {
            Debug.LogError("[CliBuild] No enabled scenes in Build Settings.");
            EditorApplication.Exit(2);
            return;
        }

        var options = new BuildPlayerOptions
        {
            scenes = scenes,
            locationPathName = locationPathName,
            target = target,
            options = BuildOptions.None,
        };

        Debug.Log($"[CliBuild] {target} -> {locationPathName} ({scenes.Length} scenes)");

        BuildReport report;
        try
        {
            report = BuildPipeline.BuildPlayer(options);
        }
        catch (Exception e)
        {
            Debug.LogError($"[CliBuild] threw: {e}");
            EditorApplication.Exit(1);
            return;
        }

        BuildSummary summary = report.summary;
        Debug.Log($"[CliBuild] result={summary.result} " +
                  $"size={summary.totalSize} bytes " +
                  $"time={summary.totalTime} " +
                  $"errors={summary.totalErrors} warnings={summary.totalWarnings}");

        // Exit code is the contract with the CLI caller:
        //   0 = Succeeded, 1 = Failed, 3 = Cancelled/Unknown
        int code = summary.result switch
        {
            BuildResult.Succeeded => 0,
            BuildResult.Failed => 1,
            _ => 3,
        };
        EditorApplication.Exit(code);
    }

    private static string Name() =>
        string.IsNullOrWhiteSpace(Application.productName) ? "Game" : Application.productName;
}
