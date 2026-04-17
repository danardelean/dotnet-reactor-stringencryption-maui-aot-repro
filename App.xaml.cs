namespace ReactorRepro;

public partial class App : Application
{
	public App()
	{
		InitializeComponent();

		// Touch MyOptions so its ctor is exercised when the app starts.
		// Not strictly needed to trigger the crash (the ConfigureFonts lambda
		// in MauiProgram.cs already does that), but left here as a second
		// crash site if you want to isolate the behavior.
		var options = new MyOptions();
		System.Diagnostics.Debug.WriteLine($"Title: {options.Title}");
	}

	protected override Window CreateWindow(IActivationState? activationState)
	{
		return new Window(new AppShell());
	}
}