import { ChangeDetectionStrategy, Component } from '@angular/core';
import { RouterOutlet } from '@angular/router';
import { OverlaysComponent } from '@shared';

@Component({
  selector: 'ws-root',
  imports: [RouterOutlet, OverlaysComponent],
  changeDetection: ChangeDetectionStrategy.OnPush,
  template: `<router-outlet /><ws-overlays />`,
})
export class App {}
