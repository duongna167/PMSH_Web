using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Http.Features;
using System.Security.Claims;
using User.Services;
using WebApp.Infrastructure;

internal static class LoginStationChecks
{
    public static async Task RunAsync()
    {
        foreach(var (query,expected) in new[] {
            ("?cardStation=THOAN","/User/Index?cardStation=thoan"),
            ("?cardStation=bad%2Fstation","/User/Index"),
            ("","/User/Index") })
        {
            var auth=new Auth();
            using var services=new ServiceCollection().AddSingleton(new SingleDeviceLoginRegistry(TimeProvider.System))
                .AddSingleton<IAuthenticationService>(auth).BuildServiceProvider();
            var context=new DefaultHttpContext { RequestServices=services };
            context.Features.Set<ISessionFeature>(new Feature { Session=new Session() });
            context.Request.Method="GET"; context.Request.Path="/"; context.Request.QueryString=new QueryString(query);
            context.Request.Headers.Accept="text/html"; context.Session.SetInt32("UserID",123);
            var next=false;
            await SingleDeviceLoginGuard.Enforce(context,()=>{next=true;return Task.CompletedTask;});
            if(next || auth.SignOuts!=1 || context.Session.GetInt32("UserID")!=null || context.Response.Headers.Location.ToString()!=expected)
                throw new Exception("Invalid login session must sign out and preserve only a valid reader station: "+query);
        }
        Console.WriteLine("PASS: expired login preserves THOAN reader bootstrap and still clears the invalid session; invalid station rejected.");
    }
    private sealed class Feature : ISessionFeature { public ISession Session {get;set;}=null!; }
    private sealed class Session : ISession
    {
        private readonly Dictionary<string,byte[]> values=new();
        public bool IsAvailable=>true; public string Id=>"smoke"; public IEnumerable<string> Keys=>values.Keys;
        public void Clear()=>values.Clear(); public void Remove(string key)=>values.Remove(key); public void Set(string key,byte[] value)=>values[key]=value;
        public bool TryGetValue(string key,out byte[] value)=>values.TryGetValue(key,out value!);
        public Task LoadAsync(CancellationToken cancellationToken=default)=>Task.CompletedTask;
        public Task CommitAsync(CancellationToken cancellationToken=default)=>Task.CompletedTask;
    }
    private sealed class Auth : IAuthenticationService
    {
        public int SignOuts;
        public Task<AuthenticateResult> AuthenticateAsync(HttpContext context,string? scheme)=>Task.FromResult(AuthenticateResult.NoResult());
        public Task ChallengeAsync(HttpContext context,string? scheme,AuthenticationProperties? properties)=>Task.CompletedTask;
        public Task ForbidAsync(HttpContext context,string? scheme,AuthenticationProperties? properties)=>Task.CompletedTask;
        public Task SignInAsync(HttpContext context,string? scheme,ClaimsPrincipal principal,AuthenticationProperties? properties)=>Task.CompletedTask;
        public Task SignOutAsync(HttpContext context,string? scheme,AuthenticationProperties? properties) { SignOuts++;return Task.CompletedTask; }
    }
}
