import sys, asyncio
from playwright.async_api import async_playwright
async def main():
    url, out = sys.argv[1], sys.argv[2]
    vw = int(sys.argv[3]) if len(sys.argv)>3 else 400; vh = int(sys.argv[4]) if len(sys.argv)>4 else 860; dpr = float(sys.argv[5]) if len(sys.argv)>5 else 1
    async with async_playwright() as p:
        b = await p.chromium.launch(args=["--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader","--ignore-gpu-blocklist"])
        pg = await b.new_page(viewport={"width":vw,"height":vh}, device_scale_factor=dpr)
        msgs=[]; pg.on("console", lambda m: msgs.append(m.text)); pg.on("pageerror", lambda e: msgs.append(str(e)))
        await pg.goto(url); 
        try: await pg.wait_for_function("document.title==='done'", timeout=120000)
        except Exception as e: print("timeout", e)
        await pg.screenshot(path=out, omit_background=True, type="png" if out.endswith(".png") else "jpeg", **({} if out.endswith(".png") else {"quality":88}))
        for m in msgs: print("LOG:", m)
        await b.close()
asyncio.run(main())
