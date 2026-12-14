using BaseBusiness.Auth;
using BaseBusiness.util;
using Microsoft.AspNetCore.Mvc;
using System.Drawing;
using System.Drawing.Imaging;

namespace WebApp.Controllers;

public class PrintBrandingController(IConfiguration configuration, IWebHostEnvironment environment,
    ILogger<PrintBrandingController> logger) : Controller
{
    [HttpGet]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public IActionResult Current()
    {
        if (HttpContext.Session.GetInt32("UserID") is not > 0) return Unauthorized();
        try
        {
            var branding = PrintBranding.Load(configuration);
            var path = PrintBranding.LogoPath(environment.WebRootPath);
            return Json(new { branding.PropertyId, branding.Name, branding.Address, branding.Telephone,
                branding.Fax, branding.Website, branding.Email,
                logoDataUrl = System.IO.File.Exists(path) ? "data:image/png;base64," + Convert.ToBase64String(System.IO.File.ReadAllBytes(path)) : "" });
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Cannot load print branding");
            return BadRequest(new { message = "Không xác định được đơn vị in. Kiểm tra Database Name trong Property hoặc cấu hình PrintBranding:PropertyId." });
        }
    }

    [HttpPost]
    [RequireFunction("admin_ICP_Property")]
    [ValidateAntiForgeryToken]
    [RequestSizeLimit(6 * 1024 * 1024)]
    public async Task<IActionResult> UploadLogo(IFormFile logo)
    {
        var loginName = HttpContext.Session.GetString("LoginName");
        var allowed = configuration.GetSection("PropertyAccess:AllowedLoginNames").Get<string[]>() ?? Array.Empty<string>();
        if (string.IsNullOrWhiteSpace(loginName) || !allowed.Any(name => string.Equals(name?.Trim(), loginName.Trim(), StringComparison.OrdinalIgnoreCase)))
            return StatusCode(StatusCodes.Status403Forbidden, new { message = "You do not have permission to access Property administration." });
        if (logo == null || logo.Length == 0 || logo.Length > 5 * 1024 * 1024)
            return BadRequest(new { message = "Chọn ảnh PNG/JPG không quá 5 MB." });
        byte[] png;
        try
        {
            using var input = logo.OpenReadStream();
            using var image = Image.FromStream(input, false, true);
            if (image.RawFormat.Guid != ImageFormat.Png.Guid && image.RawFormat.Guid != ImageFormat.Jpeg.Guid)
                return BadRequest(new { message = "Chỉ hỗ trợ ảnh PNG hoặc JPG." });
            if (image.Width > 4096 || image.Height > 4096)
                return BadRequest(new { message = "Kích thước ảnh tối đa 4096 × 4096." });
            using var output = new MemoryStream();
            image.Save(output, ImageFormat.Png);
            png = output.ToArray();
        }
        catch (ArgumentException) { return BadRequest(new { message = "File ảnh không hợp lệ." }); }
        var path = PrintBranding.LogoPath(environment.WebRootPath);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            await System.IO.File.WriteAllBytesAsync(temporary, png);
            System.IO.File.Move(temporary, path, true);
        }
        finally { if (System.IO.File.Exists(temporary)) System.IO.File.Delete(temporary); }
        return Json(new { success = true, logoDataUrl = "data:image/png;base64," + Convert.ToBase64String(png) });
    }
}
