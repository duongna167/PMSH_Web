using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;
using System.Xml.Linq;

internal static class DeploymentChecks
{
    private static readonly string Root = FindRoot();
    private static string FindRoot()
    {
        for (var directory = new DirectoryInfo(AppContext.BaseDirectory); directory != null; directory = directory.Parent)
            if (File.Exists(Path.Combine(directory.FullName,"WebApp.sln"))) return directory.FullName;
        throw new DirectoryNotFoundException("Cannot locate the PMS solution for deployment checks.");
    }
    public static void VerifySource()
    {
        var pos = XDocument.Load(Path.Combine(Root,"../POS_Web/WebUI/WebUI.csproj"));
        foreach(var required in new[] { "Controllers/WorkspaceController.cs", "Views/Shared/AppShell.cshtml",
            "Content/script/ones-shared-reader.js", "Content/script/ones-app-shell.js" })
        {
            var found = pos.Descendants().Count(e => (e.Name.LocalName is "Compile" or "Content")
                && ((string?)e.Attribute("Include"))?.Replace('\\','/') == required);
            if(found != 1) throw new Exception("POS build/publish item missing or commented out: " + required);
        }
        foreach(var project in new[] { "WebApp/WebApp.csproj", "../OneS_SSMC_Web/WebApp/WebApp.csproj" })
        {
            var xml=XDocument.Load(Path.Combine(Root,project));
            if(!xml.Descendants().Any(e=>e.Name.LocalName=="EmbeddedResource" && (string?)e.Attribute("LogicalName")=="WebApp.ReaderAppShell"))
                throw new Exception("Root shell must be embedded: " + project);
        }
        Console.WriteLine("PASS: active POS compile/publish items and embedded PMS/SMC shell declarations.");
    }

    public static void VerifyBuilds()
    {
        var output=Path.Combine(Root,"outputs/shared-reader-fix-20261218");
        foreach(var app in new[]{"PMS","SMC"})
        {
            using var file=File.OpenRead(Path.Combine(output,app,"WebApp.dll"));
            using var pe=new PEReader(file); var metadata=pe.GetMetadataReader();
            var resources=metadata.ManifestResources.Select(h=>metadata.GetManifestResource(h))
                .Where(r=>metadata.GetString(r.Name)=="WebApp.ReaderAppShell").ToArray();
            if(resources.Length!=1 || !resources[0].Implementation.IsNil)
                throw new Exception(app+" compiled DLL has no embedded root shell");
            var data=pe.GetSectionData(pe.PEHeaders.CorHeader!.ResourcesDirectory.RelativeVirtualAddress);
            var offset=checked((int)resources[0].Offset); var reader=data.GetReader(offset,data.Length-offset);
            var html=System.Text.Encoding.UTF8.GetString(reader.ReadBytes(reader.ReadInt32()));
            if(!html.Contains("id=\"ones-app\"") || !html.Contains("ones-app-shell.js"))
                throw new Exception(app+" embedded root shell content is incomplete");
        }
        using var posFile=File.OpenRead(Path.Combine(output,"POS","WebUI.dll"));
        using var posPe=new PEReader(posFile); var posMetadata=posPe.GetMetadataReader();
        if(!posMetadata.TypeDefinitions.Any(h=>posMetadata.GetString(posMetadata.GetTypeDefinition(h).Name)=="WorkspaceController"))
            throw new Exception("POS DLL does not contain WorkspaceController");
        Console.WriteLine("PASS: compiled PMS/SMC embedded resources and POS WorkspaceController.");
    }
}
