using Microsoft.Extensions.Logging;

namespace ReactorRepro;

public static class MauiProgram
{
	public static MauiApp CreateMauiApp()
	{
		var builder = MauiApp.CreateBuilder();
		builder
			.UseMauiApp<App>()
			// This lambda alone is enough to reproduce the crash: .AddFont takes
			// string literals, Reactor encrypts them, and MauiAppBuilder.Build()
			// invokes this lambda during MauiApplication.OnCreate on Android.
			// Mono FullAOT then rejects the decryption helper as invalid IL.
			.ConfigureFonts(fonts =>
			{
				fonts.AddFont("OpenSans-Regular.ttf", "OpenSansRegular");
				fonts.AddFont("OpenSans-Semibold.ttf", "OpenSansSemibold");
			});

#if DEBUG
		builder.Logging.AddDebug();
#endif

		return builder.Build();
	}
}
