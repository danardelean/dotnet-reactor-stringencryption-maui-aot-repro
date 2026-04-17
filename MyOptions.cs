namespace ReactorRepro;

/// <summary>
/// A trivial class whose default ctor assigns string literal values.
/// After .NET Reactor -stringencryption 1, those literals are replaced with
/// calls to a generated decryption helper. The helper contains IL that Mono
/// FullAOT (Android Release) rejects as invalid — see README.md for details.
/// Keeping this type in the repro so you can trigger the crash from a second
/// site (construct a MyOptions via new MyOptions() anywhere) if you want to
/// confirm the failure is not specific to the ConfigureFonts lambda.
/// </summary>
public class MyOptions
{
    public MyOptions()
    {
        Title = "Hello from MyOptions";
        Description = "A minimal repro for the -stringencryption 1 invalid-IL bug";
        ApiUrl = "https://example.com/api/v1";
    }

    public string Title { get; set; }
    public string Description { get; set; }
    public string ApiUrl { get; set; }
}
