using Administration.Controllers;
using Administration.Services.Implements;
using Administration.Services.Interfaces;
using Billing.Controllers;
using Billing.Services.Implements;
using Billing.Services.Interfaces;
using Cashiering.Controllers;
using Cashiering.Services.Implements;
using Cashiering.Services.Interfaces;
using DevExpress.AspNetCore;
using DevExpress.AspNetCore.Reporting;
using EInvoice.Controllers;
using EInvoice.Services.Implements;
using EInvoice.Services.Interfaces;
using FrontDesk.Controllers;
using FrontDesk.Services.Implements;
using FrontDesk.Services.Interfaces;
using HouseKeeping.Controllers;
using HouseKeeping.Services.Implements;
using HouseKeeping.Services.Interfaces;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Localization;
using Microsoft.AspNetCore.Mvc.ApplicationParts;
using Microsoft.Extensions.Options;
using PmsInterface;
using Microsoft.Extensions.FileProviders;
using Miscellaneous.Controllers;
using Miscellaneous.Hubs;
using Miscellaneous.Services.Implements;
using Miscellaneous.Services.Interfaces;
using NightAudit.Controllers;
using NightAudit.Services.Implements;
using NightAudit.Services.Interfaces;
using Profile.Controllers;
using Profile.Services.Implements;
using Profile.Services.Interfaces;
using Report.Controllers;
using Report.Services.Implements;
using Report.Services.Interfaces;
using Reservation.Controllers;
using Reservation.Services.Implements;
using Reservation.Services.Interfaces;
using RoomManagement.Controllers;
using RoomManagement.Services.Implements;
using RoomManagement.Services.Interfaces;
using Security.Controllers;
using Security.Services.Implements;
using Security.Services.Interfaces;
using System.Globalization;
using User.Controllers;
using User.Services.Implements;
using User.Services.Interfaces;
using WebApp.Commons.Containts;
using static BaseBusiness.Global;


var builder = WebApplication.CreateBuilder(args);
WebApp.Infrastructure.ConfiguredHosting.AddConfiguredHosting(builder);
builder.Configuration.AddJsonFile("hune.agent.server.json",optional:true,reloadOnChange:true);
builder.Services.AddDataProtection();
builder.Services.AddSingleton<OneS.Devices.StationDiscoveryRegistry>();
builder.Services.AddSingleton<FrontDesk.Hune.HuneAgentOperations>();
builder.Services.AddSingleton<FrontDesk.Hune.IHuneAgentResultSink>(services=>services.GetRequiredService<FrontDesk.Hune.HuneAgentOperations>());
builder.Services.AddSingleton<FrontDesk.Hune.HuneAgentBroker>();

// Add services to the container.
builder.Services.AddResponseCompression(options =>
{
    options.EnableForHttps = true;
    options.MimeTypes = new[] { "text/csv", "application/json" }; // L?y t? appsettings.json n?u c?n
});

var mvcBuilder = builder.Services.AddControllersWithViews();

// HouseKeeping
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(HouseKeepingController).Assembly));

// Profile
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(ProfileController).Assembly));

// Report
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(ReportController).Assembly));

// User
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(UserController).Assembly));

// Reservation
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(ReservationController).Assembly));

// FrontDesk
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(FrontDeskController).Assembly));

// Cashiering
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(CashieringController).Assembly));

// Billing
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(BillingController).Assembly));

// NightAudit
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(NightAuditController).Assembly));

// RoomManagement
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(RoomManagementController).Assembly));

// Miscellaneous
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(MiscellaneousController).Assembly));

// Administration
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(AdministrationController).Assembly));

// Email
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(EmailController).Assembly));

// Transaction Group
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(TransactionGroupController).Assembly));

// Transaction
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(TransactionController).Assembly));

// Transaction Sub Group
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(TransactionSubGroupController).Assembly));

// Article
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(ArticleController).Assembly));

// HouseKeeping Admin
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(HouseKeepingAdminController).Assembly));
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(UserGroupController).Assembly));

// E-Invoice
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(EInvoiceProviderController).Assembly));

// Reservation Allotment
mvcBuilder.PartManager.ApplicationParts.Add(
    new AssemblyPart(typeof(AllotmentController).Assembly));

builder.Services.AddHttpClient();
builder.Services.AddPmsInterfaces(builder.Configuration);
builder.Services.AddSignalR();
builder.Services.AddControllersWithViews();
builder.Services.AddDevExpressControls();
builder.Services.AddMvc();
builder.Services.ConfigureReportingServices(configurator =>
{
    configurator.ConfigureWebDocumentViewer(viewerconfigurator =>
    {
        viewerconfigurator.UseCachedReportSourceBuilder();
    });
});
builder.Services.AddControllers()
    .AddJsonOptions(options =>
    {
        options.JsonSerializerOptions.PropertyNameCaseInsensitive = true;
    });
builder.Services.AddSingleton<IHttpContextAccessor, HttpContextAccessor>();
builder.Services.AddSingleton<IHouseKeepingService, HouseKeepingService>();
builder.Services.AddSingleton<IReportService, ReportService>();
builder.Services.AddSingleton<IUserService, UserService>();
builder.Services.AddSingleton<IReservationService, ReservationService>();
builder.Services.AddSingleton<IFolioDetailService, FolioDetailService>();
builder.Services.AddSingleton<IDepositService, DepositService>();
builder.Services.AddSingleton<IRoutingService, RoutingService>();
builder.Services.AddSingleton<IFrontDeskService, FrontDeskService>();
builder.Services.AddSingleton<INotificationService, NotificationService>();
builder.Services.AddSingleton<ICashieringService, CashieringService>();
builder.Services.AddSingleton<IPostService, PostService>();
builder.Services.AddSingleton<IPostingInvoiceService, PostingService>();
builder.Services.AddSingleton<ICrashierService, CrashierService>();
builder.Services.AddSingleton<IInvoicingService, InvoicingService>();
builder.Services.AddSingleton<ITransferTransactionService, TransferTransactionService>();
builder.Services.AddSingleton<IRoomManagementService, RoomManagementService>();
builder.Services.AddSingleton<IRoomRateService, RoomRateService>();
builder.Services.AddSingleton<IRunNightAuditService, RunNightAuditService>();
builder.Services.AddSingleton<IFixedChargeService, FixedChargeService>();
builder.Services.AddSingleton<IMapTransactionService, MapTransactionService>();
builder.Services.AddSingleton<IExportRevenueService, ExportRevenueService>();
builder.Services.AddSingleton<IMiscellaneousService, MiscellaneousService>();
builder.Services.AddSingleton<IMealService, MealService>();
builder.Services.AddSingleton<IAdministrationService, AdministrationService>();
builder.Services.AddSingleton<IAdjustTransactionService, AdjustTransactionService>();
builder.Services.AddSingleton<ICloseShiftService, CloseShiftService>();
builder.Services.AddSingleton<ICashieringManagerService, CashieringManagerService>();
builder.Services.AddSingleton<IVATSearchService, VATSearchService>();
builder.Services.AddSingleton<IFolioVATSearchService, FolioVATSearchService>();
builder.Services.AddSingleton<IAccountingService, AccountingService>();
builder.Services.AddSingleton<IEmailService, EmailService>();
builder.Services.AddSingleton<ITransactionGroupService, TransactionGroupService>();

builder.Services.AddSingleton<ITransactionService, TransactionService>();
builder.Services.AddSingleton<IProfileExportService, ProfileExportService>();
builder.Services.AddSingleton<IMembershipService, MembershipService>();
builder.Services.AddSingleton<IFutureService, FutureService>();
builder.Services.AddSingleton<IHouseKeepingAdminService, HouseKeepingAdminService>();
builder.Services.AddSingleton<ITransactionSubGroupService, TransactionSubGroupService>();
builder.Services.AddSingleton<IArticleService, ArticleService>();

builder.Services.AddDistributedMemoryCache();

builder.Services.AddSingleton<IGroupReservationService, GroupReservationService>();
builder.Services.AddSingleton<IMessageService, MessageService>();
builder.Services.AddSingleton<IShareService, ShareService>();
builder.Services.AddSingleton<IGroupAdminService, GroupAdminService>();
builder.Services.AddSingleton<IGroupCheckInService, GroupCheckInService>();

//Tuan
builder.Services.AddSingleton<IRateClassService, RateClassService>();
builder.Services.AddSingleton<IRateCategoryService, RateCategory>();
builder.Services.AddSingleton<IRateCodeService, RateCodeService>();
builder.Services.AddSingleton<IRateCodeDetailService, RateCodeDetailService>();
builder.Services.AddSingleton<IRateCodeUserRightService, RateCodeUserRightService>();
builder.Services.AddSingleton<IPackageDetailService, PackageDetailService>();
builder.Services.AddSingleton<IPackageService, PackageService>();
builder.Services.AddSingleton<ITransactionArticleLinkService, TransactionArticleLinkService>();
builder.Services.AddSingleton<INewProfileService, NewProfileService>();
builder.Services.AddSingleton<IExtendProfileService, ExtendProfileService>();
builder.Services.AddSingleton<IUserGroupService, UserGroupService>();
builder.Services.AddSingleton<IUsersManagementService, UsersManagementService>();
builder.Services.AddSingleton<IPasswordHistoryService, PasswordHistoryService>();
builder.Services.AddSingleton<IUserMappingService, UserMappingService>();
builder.Services.AddSingleton<IFormAndFunctionService, FormAndFunctionService>();
builder.Services.AddSingleton<IEInvoiceProviderService, EInvoiceProviderService>();
builder.Services.AddSingleton<IEInvoicePropertyService, EInvoicePropertyService>();
// Engine hóa đơn điện tử (dựng request, gọi nhà cung cấp, ghi log)
builder.Services.AddSingleton<EInvoice.Runtime.DynamicProviderDocumentBuilder>();
builder.Services.AddSingleton<EInvoice.Runtime.ProviderExecutionService>();
builder.Services.AddSingleton<EInvoice.Runtime.PmsInvoiceContextBuilder>();
builder.Services.AddSingleton<IEInvoiceRuntimeService, EInvoiceRuntimeService>();
builder.Services.AddSingleton<IEInvoiceInvoiceService, EInvoiceInvoiceService>();
builder.Services.AddSingleton<INewInvoiceService, NewInvoiceService>();

builder.Services.AddSingleton<IAllotmentService, AllotmentService>();

builder.Services.AddSingleton<ICancelReservationService, CancelReservationService>();


builder.Services.AddAuthentication(options =>
{
    options.DefaultScheme = CookieAuthenticationDefaults.AuthenticationScheme;
    options.DefaultAuthenticateScheme = CookieAuthenticationDefaults.AuthenticationScheme;
})
.AddCookie(options =>
{
    options.ExpireTimeSpan = TimeSpan.FromMinutes(AppConstants.EXPIRE_TIME);
    options.Cookie.IsEssential = true;
    options.Cookie.Name = CookieAuthenticationDefaults.AuthenticationScheme;
    options.Cookie.Path = "/";
    options.LoginPath = "/User/Index";
    options.Cookie.HttpOnly = true;
    options.Cookie.SameSite = SameSiteMode.Lax;
});
builder.Services.AddSession(options =>
{
    options.IdleTimeout = TimeSpan.FromMinutes(30);
    options.Cookie.HttpOnly = true;
    options.Cookie.IsEssential = true;
});
builder.Services.AddLogging();
builder.Services.AddMemoryCache();
builder.Services.Configure<ContactInfo>(builder.Configuration.GetSection("ContactInfo"));

builder.Services.Configure<RequestLocalizationOptions>(options =>
{
    var supportedCultures = new[] { new CultureInfo("vi-VN") };
    options.DefaultRequestCulture = new RequestCulture("vi-VN");
    options.SupportedCultures = supportedCultures;
    options.SupportedUICultures = supportedCultures;
});
builder.Services.AddSingleton<PmsCardReaderBroker>();
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddSingleton<User.Services.SingleDeviceLoginRegistry>();
var app = builder.Build();
WebApp.Infrastructure.ConfiguredHosting.UseConfiguredHosting(app);
app.UseRequestLocalization();  // Ph?i ??t tr??c UseEndpoints
app.UseDevExpressControls();
System.Net.ServicePointManager.SecurityProtocol |= System.Net.SecurityProtocolType.Tls12;

// Configure the HTTP request pipeline.
if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Home/Error");
}

var env = builder.Environment;
app.UseStaticFiles();
var nodeModulesPath = Path.Combine(env.ContentRootPath, "node_modules");
if (app.Environment.IsDevelopment() && Directory.Exists(nodeModulesPath))
{
    app.UseStaticFiles(new StaticFileOptions
    {
        FileProvider = new PhysicalFileProvider(nodeModulesPath),
        RequestPath = "/node_modules",
    });
}


app.MapHub<TagScanHub>("/tagScanHub");
app.UseResponseCompression(); // ??t sau UseStaticFiles v� tr??c UseRouting
app.UseRouting();
app.UseWebSockets(new WebSocketOptions { KeepAliveInterval = TimeSpan.FromSeconds(30) });
// Đặt trước UseSession để việc hỏi trạng thái định kỳ không kéo dài phiên đăng nhập
app.Use(WebApp.Infrastructure.NightAuditLock.StatusEndpoint);
// Discovery is independent of user sessions and Night Audit; it cannot issue commands.
app.Use(async (context, next) =>
{
    if (HttpMethods.IsGet(context.Request.Method) && context.Request.Path.Equals("/card-reader/resolve-station", StringComparison.OrdinalIgnoreCase))
    {
        context.Response.Headers.CacheControl = "no-store";
        var result = context.RequestServices.GetRequiredService<OneS.Devices.StationDiscoveryRegistry>().Resolve(context.Connection.RemoteIpAddress);
        await context.Response.WriteAsJsonAsync(new { stationId = result.StationId, ambiguous = result.Ambiguous });
        return;
    }
    await next();
});
app.Map("/locker-device/ws", async context => await context.RequestServices.GetRequiredService<FrontDesk.Hune.HuneAgentBroker>().HandleAsync(context));
app.UseSession();
app.UseAuthentication();
app.Use(WebApp.Infrastructure.SingleDeviceLoginGuard.Enforce);
app.UseAuthorization();
app.Map("/card-reader/ws", async context =>
{
    if (!app.Configuration.GetValue<bool>("PmsCardReader:Enabled")) { context.Response.StatusCode = 503; return; }
    await context.RequestServices.GetRequiredService<PmsCardReaderBroker>().HandleAsync(context);
});
// Đang chạy Night Audit thì chặn thao tác của mọi người khác
app.Use(WebApp.Infrastructure.NightAuditLock.Enforce);

// Property administration is reserved for the login names configured by oneS.
// Keep this server-side check in addition to hiding the menu so direct URL/API
// requests cannot bypass the restriction.
var propertyAdminPaths = new HashSet<PathString>
{
    new("/PrintBranding/UploadLogo"),
    new("/Administration/GetPropertyType"),
    new("/Administration/PropertyType"),
    new("/Administration/PropertyTypeSave"),
    new("/Administration/PropertyTypeDelete"),
    new("/Administration/GetProperty"),
    new("/Administration/Property"),
    new("/Administration/PropertySave"),
    new("/Administration/PropertyDelete"),
    new("/Administration/GetPropertyPermission"),
    new("/Administration/PropertyPermission"),
    new("/Administration/PropertyPermissionSave"),
    new("/Administration/DeletePropertyPermission")
};

app.Use(async (context, next) =>
{
    if (propertyAdminPaths.Contains(context.Request.Path))
    {
        var allowedLoginNames = app.Configuration
            .GetSection("PropertyAccess:AllowedLoginNames")
            .Get<string[]>() ?? Array.Empty<string>();
        var loginName = context.Session.GetString("LoginName");
        var isAllowed = !string.IsNullOrWhiteSpace(loginName)
            && allowedLoginNames.Any(allowed =>
                string.Equals(allowed?.Trim(), loginName.Trim(), StringComparison.OrdinalIgnoreCase));

        if (!isAllowed)
        {
            context.Response.StatusCode = StatusCodes.Status403Forbidden;
            await context.Response.WriteAsJsonAsync(new
            {
                success = false,
                message = "You do not have permission to access Property administration."
            });
            return;
        }
    }

    await next();
});

app.MapGet("/", async (HttpContext context) =>
{
    context.Response.ContentType = "text/html; charset=utf-8";
    context.Response.Headers.CacheControl = "no-store";
    using var shell = System.Reflection.Assembly.GetExecutingAssembly().GetManifestResourceStream("WebApp.ReaderAppShell")
        ?? throw new InvalidOperationException("Reader app shell is missing from the application assembly.");
    await shell.CopyToAsync(context.Response.Body, context.RequestAborted);
}).AllowAnonymous();

app.MapControllerRoute(
    name: "default",
    pattern: "{controller=User}/{action=Index}/{id?}");
app.Run();
